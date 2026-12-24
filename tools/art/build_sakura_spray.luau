-- Authoring tool: returns a baked script-free leaf/flower mesh, never a runtime script.
return function()
    local service = game:GetService("AssetService")
    local mesh = assert(service:CreateEditableMesh(), "EditableMesh unavailable")
    local function blade(center, rotation, length, width, color, petal)
        local rings, cross = {}, 4
        for row = 0, 10 do
            local t = row / 10
            local outline = math.sin(math.pi * t) ^ (petal and 0.65 or 0.9)
            if petal then outline *= 1 - 0.18 * math.exp(-((t-0.94)/0.1)^2) end
            local ring = {}
            for col = 0, cross do
                local u = col / cross * 2 - 1
                local ridge = (1-u*u) * math.sin(math.pi*t)
                local localPoint = Vector3.new(u*width*outline*0.5, length*t,
                    (petal and 0.22 or 0.11)*length*ridge + length*0.09*t*t)
                ring[col+1] = mesh:AddVertex(center + rotation:VectorToWorldSpace(localPoint))
            end
            rings[row+1] = ring
        end
        for row = 1, 10 do
            for col = 1, cross do
                local corners = {rings[row][col],rings[row][col+1],rings[row+1][col+1],rings[row+1][col]}
                local shade = color:Lerp(Color3.new(1,1,1), row/10 * (petal and 0.12 or 0.035))
                local colorId = mesh:AddColor(shade,1)
                local f1 = mesh:AddTriangle(corners[1],corners[2],corners[3])
                local f2 = mesh:AddTriangle(corners[1],corners[3],corners[4])
                mesh:SetFaceColors(f1,{colorId,colorId,colorId})
                mesh:SetFaceColors(f2,{colorId,colorId,colorId})
            end
        end
    end
    for blossom = 1, 3 do
        local center = Vector3.new((blossom-2)*1.25,(blossom%2)*0.5,0)
        for petal = 1, 5 do
            blade(center,CFrame.Angles(0,0,(petal-1)*math.pi*2/5),0.95,0.72,Color3.fromRGB(228+blossom*6,160+blossom*9,184+blossom*8),true)
        end
    end
    for leaf = 1, 4 do
        blade(Vector3.new((leaf-2.5)*0.9,-0.5,-0.18),CFrame.Angles(0,math.rad(leaf%2==0 and 25 or -25),math.rad(-75+leaf*31)),1.65,0.63,Color3.fromRGB(76+leaf*7,112+leaf*6,67+leaf*5),false)
    end
    local result, content = service:CreateDataModelContentAsync(Content.fromObject(mesh))
    assert(result==Enum.CreateContentResult.Success,tostring(result))
    local part=service:CreateMeshPartAsync(content)
    part.Name="AuthoredSakuraSpray"
    part.Anchored=true;part.CanCollide=false;part.CanTouch=false;part.CanQuery=false
    part.DoubleSided=true;part.Color=Color3.new(1,1,1);part.Material=Enum.Material.SmoothPlastic
    mesh:Destroy()
    return part
end
