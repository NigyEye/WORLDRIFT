-- Reads the account language before either title loads. No remote call on the critical path.
local player = game:GetService("Players").LocalPlayer
local function choose(locale)
	local code = string.lower(string.match(locale or "", "^%a+") or "")
	return if code == "ru" then "ru" else "en"
end
local locale = player and player.LocaleId
if not locale or locale == "" then locale = game:GetService("LocalizationService").RobloxLocaleId end
if game:GetService("RunService"):IsStudio() then
	locale = workspace:GetAttribute("CombatCoreLocalePreview") or locale
end
local language = choose(locale)
local words = if language == "en" then require(script.Parent:WaitForChild("EnglishTextData")) else {}
local function text(source)
	return words[source] or source
end
return table.freeze({
	code = language,
	english = language == "en",
	title = text("РАЗЛОМ МИРОВ"),
	select = choose,
	text = text,
})
