-- Camera coordinates are local to the fighter, so both teams get the same shot.
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Ashfall = require(game:GetService("ReplicatedStorage").Shared.Config).AshfallVisual
local Effects = require(script.Parent:WaitForChild("UltimateEffects"))
local Camera = {}
local GuiService = game:GetService("GuiService")
local data = require(script.Parent:WaitForChild("UltimateShotData"))
local shots = data.Shots
local targetShot = data.Target
local current
local liveEffects = {}
function Camera.isPlaying()
	return current ~= nil
end
local function ease(t)
	t = math.clamp(t,0,1)
	return t*t*(3-2*t)
end

local function releaseCamera(restore)
	if not current then return end
	local s = current
	current = nil
	s.connection:Disconnect()
	if restore and Workspace.CurrentCamera == s.camera then
		s.camera.CFrame = s.home
		s.camera.FieldOfView = s.homeFov
	end
end

function Camera.stop(restore)
	releaseCamera(restore)
	local effects = liveEffects
	liveEffects = {}
	for _, cleanup in effects do cleanup() end
end

function Camera.play(hero,arena,fighter,duration,age,target)
	local shot = shots[hero]
	if not shot or not arena or not fighter.PrimaryPart then return false end
	local elapsed = math.max(0, age or 0)
	if elapsed >= duration then return false end
	local effectKey = {}
	local ended = false
	local cleanup = Effects.play(hero,arena,fighter,duration,elapsed,target,nil,nil,function()
		ended = true
		liveEffects[effectKey] = nil
	end)
	if not ended then liveEffects[effectKey] = cleanup end
	local camera = Workspace.CurrentCamera
	if current or not camera then return false end
	if GuiService.ReducedMotionEnabled then return true end
	local home, homeFov = camera.CFrame, camera.FieldOfView
	local s = {camera=camera, home=home, homeFov=homeFov}
	camera.CameraType = Enum.CameraType.Scriptable
	local from, fromFov = camera.CFrame, camera.FieldOfView
	s.connection = RunService.RenderStepped:Connect(function(dt)
		if not arena.Parent or not fighter.Parent or not fighter.PrimaryPart or Workspace.CurrentCamera ~= camera then
			Camera.stop(true)
			return
		end
		if GuiService.ReducedMotionEnabled then
			-- A settings change ends only the camera shot; ability effects keep their lifetime.
			releaseCamera(true)
			return
		end
		elapsed += dt
		local p = ease(elapsed/duration)
		local root = fighter.PrimaryPart.CFrame
		local offset = shot[1]:Lerp(shot[2],p)
		-- Дуга остаётся со стороны зрителя у обеих команд.
		if root.RightVector.Z < 0 then offset = Vector3.new(-offset.X, offset.Y, offset.Z) end
		local height = shot[3]
		local compact = data.SmallScreen[hero]
		if compact and camera.ViewportSize then
			local amount = ease((compact.Height-camera.ViewportSize.Y)/(compact.Height-compact.Compact))
			height += amount * compact.Lift
			offset *= 1 + amount * compact.Pullback
		end
		local eye = root:PointToWorldSpace(offset)
		local focus = root:PointToWorldSpace(Vector3.yAxis * height)
		if (hero == "pale_wanderer" or hero == "void_binder") and target and target.Parent then
			local blend = ease((elapsed / duration - targetShot.Start) / targetShot.Duration)
			local away = root.Position - target.Position
			if away.Magnitude > .01 then
				-- Отступ за дугой удерживает обоих героев в кадре при смене фокуса.
				local side = away.Unit:Cross(Vector3.yAxis)
				if side.Z < 0 then side = -side end
				local aspect = camera.ViewportSize.X / math.max(1,camera.ViewportSize.Y)
				local arc = math.sin(math.pi * blend)
				local distance = away.Magnitude * math.max(targetShot.MinDistance, targetShot.Width / math.max(targetShot.MinAspect,aspect))
				local targetEye = target.Position + away.Unit * targetShot.Distance + side * targetShot.Side + Vector3.yAxis * targetShot.Elevation
				eye = eye:Lerp(targetEye, blend) + (side * distance + Vector3.yAxis * targetShot.ArcHeight) * arc
				focus = focus:Lerp(target.Position + Vector3.yAxis * targetShot.Focus, blend)
			end
		end
		local enter = ease(elapsed/data.Enter)
		local leave = ease((elapsed-duration)/data.Exit)
		local pullback = hero == "ash_hunter" and ease((elapsed/duration-Ashfall.ReleaseFraction)/data.AshReturn) or 0
		local retreat = data.Pullback[hero]
		if retreat then pullback = ease((elapsed / duration - retreat) / (1 - retreat)) end
		local blendHome = math.max(leave, pullback)
		local close = from:Lerp(CFrame.lookAt(eye,focus),enter)
		local fov = fromFov + (data.Fov - data.Zoom*p - fromFov)*enter
		camera.CFrame = close:Lerp(home,blendHome)
		camera.FieldOfView = fov + (homeFov-fov)*blendHome
		if blendHome == 1 then releaseCamera(true) end
	end)
	current = s
	return true
end

return Camera
