--[[
	Hydrogen UI (modified from Rayfield Interface Suite)
	Original work: Copyright 2023 Sirius Software Ltd. (Apache License, Version 2.0)
	Modification by samucarapo
]]

local secureMode = false
if getgenv then
	local ok, result = pcall(function() return getgenv().HYDROGEN_SECURE end)
	if ok and result then secureMode = true end
end

local warn, print, error, assert = warn, print, error, assert
if secureMode then
	local rawError = error
	local rawAssert = assert
	warn = function(...) end
	print = function(...) end
	error = function(_, level) rawError("", level) end
	assert = function(v, ...) return rawAssert(v) end
end

local function getService(name: string)
	local service = game:GetService(name)
	return if cloneref then cloneref(service) else service
end

local UserInputService = getService("UserInputService")
local TweenService = getService("TweenService")
local Players = getService("Players")
local CoreGui = getService("CoreGui")
local HttpService = getService("HttpService")
local RunService = getService("RunService")
local GuiService = getService("GuiService")

local HYDROGEN_REPO_RAW = "https://raw.githubusercontent.com/samucarapo/hydrogenUI/main/"
local HYDROGEN_ASSETS_RAW = HYDROGEN_REPO_RAW .. "assets/"
local RAYFIELD_FALLBACK_COMMIT = "93a15484026fa46151d5ad9003c734fcff9303f3"
local RAYFIELD_FALLBACK_RAW = "https://raw.githubusercontent.com/SiriusSoftwareLtd/Rayfield/" .. RAYFIELD_FALLBACK_COMMIT .. "/"

local customAssetId: number? = nil
local disableAssetFetch = false
local assetOverrides: { [string]: string } = {}
if getgenv then
	local ok, r1 = pcall(function() return getgenv().HYDROGEN_ASSET_ID end)
	if ok and type(r1) == "number" then customAssetId = r1 end
	local ok2, r2 = pcall(function() return getgenv().DISABLE_HYDROGEN_REQUESTS end)
	if ok2 and r2 then disableAssetFetch = true end
	local ok3, tbl = pcall(function() return getgenv().HYDROGEN_ASSETS end)
	if ok3 and type(tbl) == "table" then
		for k, v in pairs(tbl) do
			if type(k) == "string" and type(v) == "string" then
				assetOverrides[tostring(k)] = v
			end
		end
	end
end

local HydrogenFolder = "HydrogenUI"
local ConfigurationFolder = HydrogenFolder .. "/Configurations"
local ConfigurationExtension = ".hdui"

local settingsTable = {
	General = {
		hydrogenOpen = { Type = "bind", Value = "K", Name = "Hydrogen Keybind" },
	},
}

local overriddenSettings: { [string]: any } = {}
local function overrideSetting(category: string, name: string, value: any)
	overriddenSettings[category .. "." .. name] = value
end

local function getSetting(category: string, name: string): any
	local key = category .. "." .. name
	if overriddenSettings[key] ~= nil then return overriddenSettings[key] end
	local cat = settingsTable[category]
	return cat and cat[name] and cat[name].Value
end

local useStudio = RunService:IsStudio() or false
local settingsCreated = false
local settingsInitialized = false
local requestFunc = (syn and syn.request) or (fluxus and fluxus.request) or (http and http.request) or http_request or request

local function callSafely(func, ...)
	if not func then return nil end
	local ok, res = pcall(func, ...)
	if not ok then
		warn("Hydrogen | Error:", res)
		return false
	end
	return res
end

local function stripTraversal(text: string): string
	local prev
	repeat
		prev = text
		text = string.gsub(text, "%.%.", "")
	until text == prev
	return text
end

local function sanitizeFolderName(value: any): string
	local text = string.gsub(string.gsub(tostring(value), "\\", "/"), "[:%c]", "")
	text = string.gsub(stripTraversal(text), "/+", "/")
	return (string.gsub(text, "^/+", ""))
end

local function sanitizeFileName(value: any): string
	local text = string.gsub(tostring(value), "[/\\%c]", "")
	return stripTraversal(text)
end

local function ensureFolder(path: string)
	if isfolder and not callSafely(isfolder, path) then
		callSafely(makefolder, path)
	end
end

local function cancelThread(thread: thread)
	if task.cancel then
		pcall(task.cancel, thread)
	end
end

local function loadWithTimeout(url: string, timeout: number?): ...any
	assert(type(url) == "string", "Expected string, got " .. type(url))
	timeout = timeout or 5
	local done = false
	local ok, res = false, nil

	local reqThread = task.spawn(function()
		local fOk, body = pcall(game.HttpGet, game, url)
		if not fOk or type(body) ~= "string" or #body == 0 then
			ok, res = false, fOk and "Empty response" or body
			done = true
			return
		end
		local fn = loadstring(body)
		if not fn then
			ok, res = false, "Compile error"
			done = true
			return
		end
		ok, res = pcall(fn)
		done = true
	end)

	local timer = task.delay(timeout, function()
		if not done then
			cancelThread(reqThread)
			res = "Request timed out"
			done = true
		end
	end)

	while not done do task.wait() end
	if coroutine.status(timer) ~= "dead" then cancelThread(timer) end
	return if ok then res else nil
end

local HydrogenLibrary
local Release = "Build 1.0.0"
local InterfaceBuild = "UU2NX"

local CFileName: string? = nil
local CLegacyFileName: string? = nil
local CEnabled = false
local Minimised = false
local Hidden = false
local Debounce = false
local searchOpen = false
local globalLoaded = false
local savedValues: { [string]: any }? = nil
local hydrogenDestroyed = false
local keybindConnections: { RBXScriptConnection } = {}

local function disconnectAll(list: { RBXScriptConnection })
	for i = #list, 1, -1 do
		local conn = list[i]
		if conn and conn.Connected then conn:Disconnect() end
		list[i] = nil
	end
end

local function loadSettings()
	local raw: string? = nil
	local ok = pcall(function()
		if callSafely(isfolder, HydrogenFolder) then
			local p = HydrogenFolder .. "/settings" .. ConfigurationExtension
			if callSafely(isfile, p) then
				raw = callSafely(readfile, p)
			end
		end
		if useStudio then
			raw = '{"General":{"hydrogenOpen":{"Value":"K","Type":"bind","Name":"Hydrogen Keybind"}}}'
		end
		local decoded = {}
		if raw then
			local dOk, dRes = pcall(function() return HttpService:JSONDecode(raw) end)
			if dOk and type(dRes) == "table" then decoded = dRes end
		end
		if settingsCreated and next(decoded) ~= nil then
			for catName, catData in pairs(decoded) do
				if type(catData) == "table" then
					for sName, sData in pairs(catData) do
						local default = settingsTable[catName] and settingsTable[catName][sName]
						if default and type(sData) == "table" and typeof(default.Value) == typeof(sData.Value) then
							default.Value = sData.Value
						end
					end
				end
			end
		end
		if settingsCreated then
			for catName, catData in pairs(settingsTable) do
				for sName, sData in pairs(catData) do
					if sData.Element then
						sData.Element:Set(getSetting(catName, sName))
					end
				end
			end
			settingsInitialized = true
		end
	end)
	if not ok and writefile then
		warn("Hydrogen | Settings load error.")
	end
end

local function saveSettings()
	local ok, encoded = pcall(function() return HttpService:JSONEncode(settingsTable) end)
	if ok then
		callSafely(writefile, HydrogenFolder .. "/settings" .. ConfigurationExtension, encoded)
	end
end

local function updateSetting(category: string, setting: string, value: any)
	if not settingsInitialized then return end
	settingsTable[category][setting].Value = value
	overriddenSettings[category .. "." .. setting] = nil
	saveSettings()
end

local function makeTheme(base: { [string]: Color3 }, overrides: { [string]: Color3 }): { [string]: Color3 }
	local t = table.clone(base)
	for k, v in pairs(overrides) do t[k] = v end
	return t
end

local BASE_THEME = {
	TextColor = Color3.fromRGB(240, 240, 240),
	Background = Color3.fromRGB(22, 22, 25),
	Topbar = Color3.fromRGB(30, 30, 34),
	Shadow = Color3.fromRGB(16, 16, 18),
	NotificationBackground = Color3.fromRGB(20, 20, 23),
	NotificationActionsBackground = Color3.fromRGB(230, 230, 230),
	TabBackground = Color3.fromRGB(70, 70, 78),
	TabStroke = Color3.fromRGB(85, 85, 95),
	TabBackgroundSelected = Color3.fromRGB(215, 215, 225),
	TabTextColor = Color3.fromRGB(235, 235, 240),
	SelectedTabTextColor = Color3.fromRGB(35, 35, 40),
	ElementBackground = Color3.fromRGB(32, 32, 36),
	ElementBackgroundHover = Color3.fromRGB(40, 40, 46),
	SecondaryElementBackground = Color3.fromRGB(25, 25, 29),
	ElementStroke = Color3.fromRGB(50, 50, 58),
	SecondaryElementStroke = Color3.fromRGB(40, 40, 46),
	SliderBackground = Color3.fromRGB(38, 194, 163),
	SliderProgress = Color3.fromRGB(38, 194, 163),
	SliderStroke = Color3.fromRGB(72, 220, 190),
	ToggleBackground = Color3.fromRGB(30, 30, 34),
	ToggleEnabled = Color3.fromRGB(38, 194, 163),
	ToggleDisabled = Color3.fromRGB(95, 95, 105),
	ToggleEnabledStroke = Color3.fromRGB(72, 220, 190),
	ToggleDisabledStroke = Color3.fromRGB(120, 120, 130),
	ToggleEnabledOuterStroke = Color3.fromRGB(38, 194, 163),
	ToggleDisabledOuterStroke = Color3.fromRGB(65, 65, 72),
	DropdownSelected = Color3.fromRGB(42, 42, 48),
	DropdownUnselected = Color3.fromRGB(30, 30, 34),
	InputBackground = Color3.fromRGB(30, 30, 34),
	InputStroke = Color3.fromRGB(65, 65, 74),
	PlaceholderColor = Color3.fromRGB(170, 170, 180),
}

HydrogenLibrary = {
	Flags = {},
	Theme = {
		Default = BASE_THEME,
		Hydrogen = makeTheme(BASE_THEME, {
			Background = Color3.fromRGB(20, 18, 26),
			Topbar = Color3.fromRGB(28, 24, 36),
			ElementBackground = Color3.fromRGB(34, 30, 45),
			ElementBackgroundHover = Color3.fromRGB(44, 38, 58),
			SliderBackground = Color3.fromRGB(130, 10, 209),
			SliderProgress = Color3.fromRGB(130, 10, 209),
			SliderStroke = Color3.fromRGB(38, 194, 163),
			ToggleEnabled = Color3.fromRGB(38, 194, 163),
			ToggleEnabledStroke = Color3.fromRGB(130, 10, 209),
		}),
		Ocean = makeTheme(BASE_THEME, {
			TextColor = Color3.fromRGB(230, 240, 240),
			Background = Color3.fromRGB(20, 30, 30),
			Topbar = Color3.fromRGB(25, 40, 40),
			ElementBackground = Color3.fromRGB(30, 50, 50),
			SliderBackground = Color3.fromRGB(0, 140, 140),
			SliderProgress = Color3.fromRGB(0, 160, 160),
			ToggleEnabled = Color3.fromRGB(0, 130, 130),
		}),
		Light = makeTheme(BASE_THEME, {
			TextColor = Color3.fromRGB(40, 40, 40),
			Background = Color3.fromRGB(245, 245, 245),
			Topbar = Color3.fromRGB(230, 230, 230),
			Shadow = Color3.fromRGB(200, 200, 200),
			ElementBackground = Color3.fromRGB(240, 240, 240),
			ElementBackgroundHover = Color3.fromRGB(225, 225, 225),
			SecondaryElementBackground = Color3.fromRGB(235, 235, 235),
			ElementStroke = Color3.fromRGB(210, 210, 210),
			InputBackground = Color3.fromRGB(240, 240, 240),
			InputStroke = Color3.fromRGB(180, 180, 180),
			PlaceholderColor = Color3.fromRGB(140, 140, 140),
		}),
		Amethyst = makeTheme(BASE_THEME, {
			Background = Color3.fromRGB(30, 20, 40),
			Topbar = Color3.fromRGB(40, 25, 50),
			ElementBackground = Color3.fromRGB(45, 30, 60),
			SliderBackground = Color3.fromRGB(130, 80, 180),
			SliderProgress = Color3.fromRGB(150, 100, 200),
			ToggleEnabled = Color3.fromRGB(120, 60, 150),
		}),
		DarkBlue = makeTheme(BASE_THEME, {
			TextColor = Color3.fromRGB(230, 230, 230),
			Background = Color3.fromRGB(20, 25, 30),
			Topbar = Color3.fromRGB(30, 35, 40),
			ElementBackground = Color3.fromRGB(30, 35, 40),
			SliderBackground = Color3.fromRGB(0, 120, 210),
			SliderProgress = Color3.fromRGB(0, 150, 240),
			ToggleEnabled = Color3.fromRGB(0, 120, 210),
		}),
	},
}

local function parentGui(gui: GuiObject)
	if gethui then
		gui.Parent = gethui()
	elseif syn and syn.protect_gui then
		syn.protect_gui(gui)
		gui.Parent = CoreGui
	elseif not useStudio and CoreGui:FindFirstChild("RobloxGui") then
		gui.Parent = CoreGui:FindFirstChild("RobloxGui")
	elseif not useStudio then
		gui.Parent = CoreGui
	end
end

local HydrogenAssetId = customAssetId or 10804731440
local function fetchRootGui()
	if useStudio then return script.Parent:FindFirstChild("Hydrogen") or script.Parent:FindFirstChild("Rayfield") end
	return game:GetObjects("rbxassetid://" .. tostring(HydrogenAssetId))[1]
end

local RootGui = fetchRootGui()
local buildAttempts = 0
while RootGui and buildAttempts < 2 do
	local buildVal = RootGui:FindFirstChild("Build")
	if buildVal and buildVal.Value == InterfaceBuild then break end
	if not useStudio and buildAttempts == 0 then
		warn("Hydrogen | Build mismatch, retrying.")
	end
	local old = RootGui
	RootGui = fetchRootGui()
	if old and not useStudio then old:Destroy() end
	buildAttempts += 1
end

assert(RootGui, "Hydrogen | Failed to load UI container.")
RootGui.Name = "Hydrogen"
RootGui.Enabled = false
RootGui.DisplayOrder = 100
parentGui(RootGui)

local TEARDOWN_EVENT = "HydrogenTeardown"
local function retireInterface(iface: Instance)
	if iface:IsA("ScreenGui") then iface.Enabled = false end
	iface.Name = "Hydrogen-Old"
	local ev = iface:FindFirstChild(TEARDOWN_EVENT)
	if ev and ev:IsA("BindableEvent") then
		pcall(function() ev:Fire() end)
	end
end

if not useStudio and RootGui.Parent then
	for _, child in ipairs(RootGui.Parent:GetChildren()) do
		if child.Name == RootGui.Name and child ~= RootGui then
			retireInterface(child)
		end
	end
end

do
	local teardown = Instance.new("BindableEvent")
	teardown.Name = TEARDOWN_EVENT
	teardown.Event:Connect(function()
		if not hydrogenDestroyed and type(HydrogenLibrary.Destroy) == "function" then
			HydrogenLibrary:Destroy()
		end
	end)
	teardown.Parent = RootGui
end

local customAssets: { [string]: string } = {}
do
	local assetFiles = {
		["111263549366178"] = "111263549366178.png",
		["77891951053543"] = "77891951053543.png",
		["78137979054938"] = "78137979054938.png",
		["80503127983237"] = "80503127983237.png",
		["10137832201"] = "10137832201.png",
		["10137941941"] = "10137941941.png",
		["11036884234"] = "11036884234.png",
		["11413591840"] = "11413591840.png",
		["11745872910"] = "11745872910.png",
		["18458939117"] = "18458939117.png",
		["3259050989"] = "3259050989.png",
		["3523728077"] = "3523728077.png",
		["3602733521"] = "3602733521.png",
		["4483362458"] = "4483362458.png",
		["5587865193"] = "5587865193.png",
	}

	for id in pairs(assetFiles) do
		customAssets[id] = assetOverrides[id] or (if secureMode then "" else ("rbxassetid://" .. id))
	end

	local hasFs = type(getcustomasset) == "function" and type(writefile) == "function" and type(makefolder) == "function" and type(isfile) == "function" and type(isfolder) == "function"
	if hasFs and not disableAssetFetch and requestFunc then
		local assetDir = HydrogenFolder .. "/Assets"
		ensureFolder(HydrogenFolder)
		ensureFolder(assetDir)
		local pending = 0
		for id, fileName in pairs(assetFiles) do
			if not assetOverrides[id] then
				local filePath = assetDir .. "/" .. fileName
				local exists = callSafely(isfile, filePath)
				if not exists then
					pending += 1
					task.spawn(function()
						local urls = {
							HYDROGEN_ASSETS_RAW .. fileName,
							RAYFIELD_FALLBACK_RAW .. "assets/" .. fileName,
						}
						for _, url in ipairs(urls) do
							local ok, res = pcall(requestFunc, { Url = url, Method = "GET" })
							if ok and type(res) == "table" and (res.StatusCode == nil or res.StatusCode == 200) and type(res.Body) == "string" and res.Body:sub(1, 8) == "\137PNG\r\n\26\n" then
								pcall(writefile, filePath, res.Body)
								break
							end
						end
						pending -= 1
					end)
				end
			end
		end
		local t0 = os.clock()
		while pending > 0 and os.clock() - t0 < 4 do task.wait(0.1) end
		for id, fileName in pairs(assetFiles) do
			if not assetOverrides[id] then
				local filePath = assetDir .. "/" .. fileName
				if callSafely(isfile, filePath) then
					local ok, uri = pcall(getcustomasset, filePath)
					if ok and type(uri) == "string" and uri ~= "" then customAssets[id] = uri end
				end
			end
		end
	end

	local function setImg(obj: Instance?, id: string, clearRect: boolean?)
		if not obj or (not obj:IsA("ImageLabel") and not obj:IsA("ImageButton")) then return end
		local uri = customAssets[id]
		if not uri or uri == "" then return end
		obj.Image = uri
		if clearRect then
			obj.ImageRectOffset = Vector2.zero
			obj.ImageRectSize = Vector2.zero
		end
	end

	local main = RootGui:FindFirstChild("Main")
	local topbar = main and main:FindFirstChild("Topbar")
	local elements = main and main:FindFirstChild("Elements")
	local tpl = elements and elements:FindFirstChild("Template")
	local notifs = RootGui:FindFirstChild("Notifications")
	local loading = RootGui:FindFirstChild("Loading")

	if main then
		setImg(main:FindFirstChild("Shadow") and main.Shadow:FindFirstChild("Image"), "5587865193")
		if main:FindFirstChild("Search") then
			setImg(main.Search:FindFirstChild("Search"), "18458939117")
			setImg(main.Search:FindFirstChild("Shadow"), "5587865193")
		end
	end
	if topbar then
		setImg(topbar:FindFirstChild("Hide"), "10137832201")
		setImg(topbar:FindFirstChild("ChangeSize"), "10137941941")
		setImg(topbar:FindFirstChild("Settings"), "80503127983237")
		setImg(topbar:FindFirstChild("Icon"), "78137979054938")
		setImg(topbar:FindFirstChild("Search"), "18458939117", true)
	end
	if tpl then
		local toggle = tpl:FindFirstChild("Toggle")
		if toggle and toggle:FindFirstChild("Switch") then setImg(toggle.Switch:FindFirstChild("Shadow"), "3602733521") end
		local slider = tpl:FindFirstChild("Slider")
		if slider and slider:FindFirstChild("Main") then setImg(slider.Main:FindFirstChild("Shadow"), "3602733521") end
		local label = tpl:FindFirstChild("Label")
		if label then setImg(label:FindFirstChild("Icon"), "11745872910") end
		local cp = tpl:FindFirstChild("ColorPicker")
		if cp and cp:FindFirstChild("CPBackground") then
			local mainCP = cp.CPBackground:FindFirstChild("MainCP")
			setImg(mainCP, "11413591840")
			if mainCP then setImg(mainCP:FindFirstChild("MainPoint"), "3259050989") end
			if cp:FindFirstChild("ColorSlider") then setImg(cp.ColorSlider:FindFirstChild("SliderPoint"), "3259050989") end
		end
	end
	if notifs and notifs:FindFirstChild("Template") then
		setImg(notifs.Template:FindFirstChild("Icon"), "77891951053543")
		setImg(notifs.Template:FindFirstChild("Shadow"), "3523728077")
	end
	if loading then setImg(loading:FindFirstChild("Banner"), "111263549366178") end
end

local useMobileSizing = RootGui.AbsoluteSize.X < 1024 and RootGui.AbsoluteSize.Y < 768
local useMobilePrompt = UserInputService.TouchEnabled

local Main = RootGui.Main
local MPrompt = RootGui:FindFirstChild("Prompt")
local Topbar = Main.Topbar
local Elements = Main.Elements
local LoadingFrame = Main.LoadingFrame
local TabList = Main.TabList
local dragBar = RootGui:FindFirstChild("Drag")
local dragInteract = dragBar and dragBar:FindFirstChild("Interact") or nil
local dragBarCosmetic = dragBar and dragBar:FindFirstChild("Drag") or nil
local Notifications = RootGui.Notifications

local dragOffset = 255
local dragOffsetMobile = 150
LoadingFrame.Version.Text = Release

local Icons = useStudio and (script.Parent:FindFirstChild("icons") and require(script.Parent.icons))
	or loadWithTimeout(HYDROGEN_REPO_RAW .. "icons.lua")
	or loadWithTimeout(RAYFIELD_FALLBACK_RAW .. "icons.lua")
local SelectedTheme = HydrogenLibrary.Theme.Default

local function resolveIcon(icon: any): (string, Vector2?, Vector2?)
	if not icon or icon == 0 then return "", nil, nil end
	if type(icon) == "string" and (icon:find("rbxasset://", 1, true) == 1 or icon:find("rbxthumb://", 1, true) == 1) then
		return icon, nil, nil
	end
	if secureMode then return "", nil, nil end
	if type(icon) == "number" then return "rbxassetid://" .. tostring(icon), nil, nil end
	if type(icon) == "string" and Icons then
		local key = icon:lower():match("^%s*(.-)%s*$")
		local entry = Icons["48px"] and Icons["48px"][key]
		if entry then
			return "rbxassetid://" .. tostring(entry[1]), Vector2.new(entry[3][1], entry[3][2]), Vector2.new(entry[2][1], entry[2][2])
		end
	end
	return "", nil, nil
end

local function tween(obj: Instance, time: number, props: { [string]: any }, style: Enum.EasingStyle?, dir: Enum.EasingDirection?)
	local t = TweenService:Create(obj, TweenInfo.new(time, style or Enum.EasingStyle.Exponential, dir or Enum.EasingDirection.Out), props)
	t:Play()
	return t
end

local function ChangeTheme(theme)
	if typeof(theme) == "string" then
		local found = HydrogenLibrary.Theme[theme]
		if type(found) ~= "table" then error("No theme named " .. theme) end
		SelectedTheme = found
	elseif typeof(theme) == "table" then
		SelectedTheme = makeTheme(HydrogenLibrary.Theme.Default, theme)
	end

	Main.BackgroundColor3 = SelectedTheme.Background
	Topbar.BackgroundColor3 = SelectedTheme.Topbar
	Topbar.CornerRepair.BackgroundColor3 = SelectedTheme.Topbar
	Main.Shadow.Image.ImageColor3 = SelectedTheme.Shadow

	Topbar.ChangeSize.ImageColor3 = SelectedTheme.TextColor
	Topbar.Hide.ImageColor3 = SelectedTheme.TextColor
	Topbar.Search.ImageColor3 = SelectedTheme.TextColor
	if Topbar:FindFirstChild("Settings") then
		Topbar.Settings.ImageColor3 = SelectedTheme.TextColor
		Topbar.Divider.BackgroundColor3 = SelectedTheme.ElementStroke
	end

	Main.Search.BackgroundColor3 = SelectedTheme.TextColor
	Main.Search.Shadow.ImageColor3 = SelectedTheme.TextColor
	Main.Search.Search.ImageColor3 = SelectedTheme.TextColor
	Main.Search.Input.PlaceholderColor3 = SelectedTheme.TextColor
	Main.Search.UIStroke.Color = SelectedTheme.SecondaryElementStroke

	for _, desc in ipairs(RootGui:GetDescendants()) do
		if desc:IsA("TextLabel") or desc:IsA("TextBox") then
			if desc.Parent and desc.Parent.Parent ~= Notifications then
				desc.TextColor3 = SelectedTheme.TextColor
			end
		end
	end

	for _, page in ipairs(Elements:GetChildren()) do
		if page:IsA("ScrollingFrame") then
			for _, el in ipairs(page:GetChildren()) do
				if el:IsA("Frame") and el:FindFirstChild("UIStroke") and el.Name ~= "SectionTitle" and el.Name ~= "Divider" and el.Name ~= "SectionSpacing" then
					el.BackgroundColor3 = SelectedTheme.ElementBackground
					el.UIStroke.Color = SelectedTheme.ElementStroke
				end
			end
		end
	end
end

local function makeDraggable(object: GuiObject, dragObject: GuiObject?, enableTaptic: boolean?, tapticOffset: { number }?)
	if not dragObject then return end
	local dragging = false
	local relative = Vector2.zero
	local inset = Vector2.zero
	local gui = object:FindFirstAncestorWhichIsA("ScreenGui")
	if gui and gui.IgnoreGuiInset then inset = GuiService:GetGuiInset() end

	if dragBar and enableTaptic and dragBarCosmetic then
		dragBar.MouseEnter:Connect(function()
			if not dragging and not Hidden then
				tween(dragBarCosmetic, 0.25, { BackgroundTransparency = 0.5, Size = UDim2.new(0, 120, 0, 4) }, Enum.EasingStyle.Back)
			end
		end)
		dragBar.MouseLeave:Connect(function()
			if not dragging and not Hidden then
				tween(dragBarCosmetic, 0.25, { BackgroundTransparency = 0.7, Size = UDim2.new(0, 100, 0, 4) }, Enum.EasingStyle.Back)
			end
		end)
	end

	dragObject.InputBegan:Connect(function(input, processed)
		if processed then return end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			relative = object.AbsolutePosition + object.AbsoluteSize * object.AnchorPoint - UserInputService:GetMouseLocation()
			if enableTaptic and not Hidden and dragBarCosmetic then
				tween(dragBarCosmetic, 0.35, { Size = UDim2.new(0, 110, 0, 4), BackgroundTransparency = 0 }, Enum.EasingStyle.Back)
			end
		end
	end)

	local endedConn = UserInputService.InputEnded:Connect(function(input)
		if not dragging then return end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
			if enableTaptic and not Hidden and dragBarCosmetic then
				tween(dragBarCosmetic, 0.35, { Size = UDim2.new(0, 100, 0, 4), BackgroundTransparency = 0.7 }, Enum.EasingStyle.Back)
			end
		end
	end)

	local stepConn = RunService.RenderStepped:Connect(function()
		if not dragging or Hidden then return end
		local pos = UserInputService:GetMouseLocation() + relative + inset
		object.Position = UDim2.fromOffset(pos.X, pos.Y)
		if dragBar and tapticOffset then
			dragBar.Position = UDim2.fromOffset(pos.X, pos.Y + (useMobileSizing and tapticOffset[2] or tapticOffset[1]))
		end
	end)

	object.Destroying:Connect(function()
		endedConn:Disconnect()
		stepConn:Disconnect()
	end)
end

local function packColor(c: Color3)
	return { R = c.R * 255, G = c.G * 255, B = c.B * 255 }
end

local function unpackColor(t: { R: number, G: number, B: number })
	return Color3.fromRGB(t.R, t.G, t.B)
end

local function applySaved(flag, val)
	if flag.Type == "ColorPicker" then
		flag:Set(unpackColor(val))
	elseif (flag.CurrentValue or flag.CurrentKeybind or flag.CurrentOption or flag.Color) ~= val then
		flag:Set(val)
	end
end

local function LoadConfiguration(raw: string)
	local ok, data = pcall(function() return HttpService:JSONDecode(raw) end)
	if not ok or type(data) ~= "table" then
		warn("Hydrogen | Failed to decode config.")
		return false
	end
	local changed = false
	for name, flag in pairs(HydrogenLibrary.Flags) do
		local val = data[name]
		if val ~= nil then
			changed = true
			task.spawn(applySaved, flag, val)
		end
	end
	savedValues = data
	return changed
end

local function registerFlag(element)
	local isNew = HydrogenLibrary.Flags[element.Flag] == nil
	HydrogenLibrary.Flags[element.Flag] = element
	local val = savedValues and savedValues[element.Flag]
	if isNew and val ~= nil then
		task.defer(applySaved, element, val)
	end
end

local function SaveConfiguration()
	if not CEnabled or not globalLoaded or not CFileName then return end
	local data: { [string]: any } = {}
	for k, v in pairs(HydrogenLibrary.Flags) do
		if v.Type == "ColorPicker" then
			data[k] = packColor(v.Color)
		else
			data[k] = v.CurrentValue ~= nil and v.CurrentValue or (v.CurrentKeybind or v.CurrentOption or v.Color)
		end
	end
	for k, v in pairs(savedValues or {}) do
		if HydrogenLibrary.Flags[k] == nil then data[k] = v end
	end
	savedValues = data
	callSafely(writefile, ConfigurationFolder .. "/" .. CFileName .. ConfigurationExtension, HttpService:JSONEncode(data))
end

function HydrogenLibrary:Notify(data)
	if hydrogenDestroyed then return end
	task.spawn(function()
		local n = Notifications.Template:Clone()
		n.Name = data.Title or "Notification"
		n.Parent = Notifications
		n.LayoutOrder = #Notifications:GetChildren()
		n.Visible = false

		n.Title.Text = data.Title or "Hydrogen"
		n.Description.Text = data.Content or ""
		if data.Image then
			local img, ro, rs = resolveIcon(data.Image)
			n.Icon.Image = img
			if ro then n.Icon.ImageRectOffset = ro end
			if rs then n.Icon.ImageRectSize = rs end
		else
			n.Icon.Image = ""
		end

		n.Title.TextColor3 = SelectedTheme.TextColor
		n.Description.TextColor3 = SelectedTheme.TextColor
		n.BackgroundColor3 = SelectedTheme.Background
		n.UIStroke.Color = SelectedTheme.TextColor
		n.Icon.ImageColor3 = SelectedTheme.TextColor

		n.BackgroundTransparency = 1
		n.Title.TextTransparency = 1
		n.Description.TextTransparency = 1
		n.UIStroke.Transparency = 1
		n.Shadow.ImageTransparency = 1
		n.Icon.ImageTransparency = 1
		n.Size = UDim2.new(1, -60, 0, 0)

		task.wait()
		n.Visible = true
		local h = math.max(n.Title.TextBounds.Y + n.Description.TextBounds.Y + 31, 60)
		tween(n, 0.5, { Size = UDim2.new(1, 0, 0, h) })
		task.wait(0.15)
		tween(n, 0.35, { BackgroundTransparency = 0.45 })
		tween(n.Title, 0.3, { TextTransparency = 0 })
		tween(n.Icon, 0.3, { ImageTransparency = 0 })
		tween(n.Description, 0.3, { TextTransparency = 0.35 })
		tween(n.UIStroke, 0.35, { Transparency = 0.92 })
		tween(n.Shadow, 0.3, { ImageTransparency = 0.82 })

		local dur = data.Duration or math.min(math.max(#n.Description.Text * 0.08 + 2.5, 3), 8)
		task.wait(dur)

		n.Icon.Visible = false
		tween(n, 0.4, { BackgroundTransparency = 1, Size = UDim2.new(1, -90, 0, 0) })
		tween(n.Title, 0.3, { TextTransparency = 1 })
		tween(n.Description, 0.3, { TextTransparency = 1 })
		tween(n.UIStroke, 0.3, { Transparency = 1 })
		tween(n.Shadow, 0.3, { ImageTransparency = 1 })
		task.wait(0.45)
		n:Destroy()
	end)
end

local function setTabButtonsVisible(show: boolean)
	for _, btn in ipairs(TabList:GetChildren()) do
		if btn:IsA("Frame") and btn.Name ~= "Placeholder" and btn.Name ~= "Template" then
			if show then
				local active = tostring(Elements.UIPageLayout.CurrentPage) == btn.Title.Text
				tween(btn, 0.3, { BackgroundTransparency = active and 0 or 0.7 })
				tween(btn.Image, 0.3, { ImageTransparency = active and 0 or 0.2 })
				tween(btn.Title, 0.3, { TextTransparency = active and 0 or 0.2 })
				tween(btn.UIStroke, 0.3, { Transparency = active and 1 or 0.5 })
			else
				tween(btn, 0.3, { BackgroundTransparency = 1 })
				tween(btn.Image, 0.3, { ImageTransparency = 1 })
				tween(btn.Title, 0.3, { TextTransparency = 1 })
				tween(btn.UIStroke, 0.3, { Transparency = 1 })
			end
		end
	end
end

local function setElementsVisible(show: boolean)
	for _, page in ipairs(Elements:GetChildren()) do
		if page:IsA("ScrollingFrame") and page.Name ~= "Template" and page.Name ~= "Placeholder" then
			for _, el in ipairs(page:GetChildren()) do
				if el:IsA("Frame") and el.Name ~= "SectionSpacing" and el.Name ~= "Placeholder" then
					if el.Name == "SectionTitle" or el.Name == "SearchTitle" then
						tween(el.Title, 0.3, { TextTransparency = show and 0.4 or 1 })
					elseif el.Name == "Divider" then
						tween(el.Divider, 0.3, { BackgroundTransparency = show and 0.85 or 1 })
					else
						tween(el, 0.3, { BackgroundTransparency = show and (el:GetAttribute("BackgroundTransparencyTarget") or 0) or 1 })
						if el:FindFirstChild("UIStroke") then
							tween(el.UIStroke, 0.3, { Transparency = show and (el:GetAttribute("UIStrokeTransparencyTarget") or 0) or 1 })
						end
						if el:FindFirstChild("Title") then
							tween(el.Title, 0.3, { TextTransparency = show and (el:GetAttribute("TitleTextTransparencyTarget") or 0) or 1 })
						end
					end
					for _, child in ipairs(el:GetChildren()) do
						if child:IsA("GuiObject") then child.Visible = show end
					end
				end
			end
		end
	end
end

local function closeSearch()
	searchOpen = false
	tween(Main.Search, 0.3, { BackgroundTransparency = 1, Size = UDim2.new(1, -55, 0, 30) }, Enum.EasingStyle.Quint)
	tween(Main.Search.Input, 0.15, { TextTransparency = 1 }, Enum.EasingStyle.Quint)
	setTabButtonsVisible(true)
	Main.Search.Input.Text = ""
	Main.Search.Input.Interactable = false
	task.wait(0.25)
	Main.Search.Visible = false
end

local function openSearch()
	searchOpen = true
	Main.Search.Visible = true
	Main.Search.Input.Interactable = true
	Main.Search.Size = UDim2.new(1, 0, 0, 60)
	Main.Search.Position = UDim2.new(0.5, 0, 0, 65)
	setTabButtonsVisible(false)
	Main.Search.Input:CaptureFocus()
	tween(Main.Search, 0.4, { Position = UDim2.new(0.5, 0, 0, 57), BackgroundTransparency = 0.9, Size = UDim2.new(1, -35, 0, 35) })
	tween(Main.Search.Input, 0.3, { TextTransparency = 0.2 })
end

local function Hide(notify: boolean?)
	if MPrompt then
		MPrompt.Position = UDim2.new(0.5, 0, 0, -50)
		MPrompt.Size = UDim2.new(0, 40, 0, 10)
		MPrompt.BackgroundTransparency = 1
		MPrompt.Title.TextTransparency = 1
		MPrompt.Visible = true
	end
	task.spawn(closeSearch)
	Debounce = true
	if notify then
		local hint = useMobilePrompt and "tap 'Show'" or ("press " .. tostring(getSetting("General", "hydrogenOpen")))
		HydrogenLibrary:Notify({ Title = "Hydrogen UI", Content = "Hidden — " .. hint .. " to restore.", Duration = 5 })
	end
	tween(Main, 0.45, { Size = UDim2.new(0, 470, 0, 0), BackgroundTransparency = 1 })
	tween(Topbar, 0.45, { Size = UDim2.new(0, 470, 0, 45), BackgroundTransparency = 1 })
	tween(Main.Shadow.Image, 0.45, { ImageTransparency = 1 })
	if dragBarCosmetic then tween(dragBarCosmetic, 0.25, { BackgroundTransparency = 1 }) end
	if useMobilePrompt and MPrompt then
		tween(MPrompt, 0.45, { Size = UDim2.new(0, 120, 0, 30), Position = UDim2.new(0.5, 0, 0, 20), BackgroundTransparency = 0.3 })
		tween(MPrompt.Title, 0.45, { TextTransparency = 0.2 })
	end
	setTabButtonsVisible(false)
	setElementsVisible(false)
	if dragInteract then dragInteract.Visible = false end
	task.wait(0.45)
	Main.Visible = false
	Debounce = false
end

local function Maximise()
	Debounce = true
	Topbar.ChangeSize.Image = customAssets["10137941941"] or Topbar.ChangeSize.Image
	tween(Main, 0.45, { Size = useMobileSizing and UDim2.new(0, 500, 0, 275) or UDim2.new(0, 500, 0, 475) })
	tween(Topbar, 0.45, { Size = UDim2.new(0, 500, 0, 45) })
	tween(Main.Shadow.Image, 0.45, { ImageTransparency = 0.6 })
	TabList.Visible = true
	task.wait(0.15)
	Elements.Visible = true
	setElementsVisible(true)
	setTabButtonsVisible(true)
	task.wait(0.35)
	Debounce = false
end

local function Unhide()
	Debounce = true
	Main.Position = UDim2.new(0.5, 0, 0.5, 0)
	Main.Visible = true
	tween(Main, 0.45, { Size = useMobileSizing and UDim2.new(0, 500, 0, 275) or UDim2.new(0, 500, 0, 475), BackgroundTransparency = 0 })
	tween(Topbar, 0.45, { Size = UDim2.new(0, 500, 0, 45), BackgroundTransparency = 0 })
	tween(Main.Shadow.Image, 0.5, { ImageTransparency = 0.6 })
	if MPrompt then
		tween(MPrompt, 0.4, { Size = UDim2.new(0, 40, 0, 10), Position = UDim2.new(0.5, 0, 0, -50), BackgroundTransparency = 1 })
		task.delay(0.4, function() if MPrompt then MPrompt.Visible = false end end)
	end
	if Minimised then task.spawn(Maximise) end
	if dragBar then dragBar.Position = UDim2.new(0.5, 0, 0.5, useMobileSizing and dragOffsetMobile or dragOffset) end
	if dragInteract then dragInteract.Visible = true end
	setTabButtonsVisible(true)
	setElementsVisible(true)
	task.wait(0.45)
	Minimised = false
	Debounce = false
end

local function Minimise()
	Debounce = true
	Topbar.ChangeSize.Image = customAssets["11036884234"] or Topbar.ChangeSize.Image
	task.spawn(closeSearch)
	setTabButtonsVisible(false)
	setElementsVisible(false)
	tween(Main, 0.45, { Size = UDim2.new(0, 495, 0, 45) })
	tween(Topbar, 0.45, { Size = UDim2.new(0, 495, 0, 45) })
	tween(Main.Shadow.Image, 0.4, { ImageTransparency = 1 })
	task.wait(0.25)
	Elements.Visible = false
	TabList.Visible = false
	task.wait(0.2)
	Debounce = false
end

local function createSettings(window)
	if not (writefile and isfile and readfile and isfolder and makefolder) and not useStudio then
		if Topbar:FindFirstChild("Settings") then Topbar.Settings.Visible = false end
		return
	end
	local tab = window:CreateTab("Hydrogen Settings", 0, true)
	if TabList:FindFirstChild("Hydrogen Settings") then TabList["Hydrogen Settings"].LayoutOrder = 1000 end
	if Elements:FindFirstChild("Hydrogen Settings") then Elements["Hydrogen Settings"].LayoutOrder = 1000 end
	for catName, cat in pairs(settingsTable) do
		tab:CreateSection(catName)
		for sName, s in pairs(cat) do
			if s.Type == "bind" then
				s.Element = tab:CreateKeybind({
					Name = s.Name,
					CurrentKeybind = s.Value,
					HoldToInteract = false,
					Ext = true,
					CallOnChange = true,
					Callback = function(v) updateSetting(catName, sName, v) end,
				})
			end
		end
	end
	settingsCreated = true
	loadSettings()
	saveSettings()
end

function HydrogenLibrary:CreateWindow(Settings)
	Settings = Settings or {}
	if RootGui:FindFirstChild("Loading") and (not getgenv or not getgenv().hydrogenCached) then
		RootGui.Enabled = true
		RootGui.Loading.Visible = true
		task.wait(1.0)
		RootGui.Loading.Visible = false
	end
	if getgenv then getgenv().hydrogenCached = true end

	if Settings.ToggleUIKeybind then
		local kb = Settings.ToggleUIKeybind
		if type(kb) == "string" then
			local ok = pcall(function() return Enum.KeyCode[kb] end)
			if not ok then kb = kb:upper() end
			assert(pcall(function() return Enum.KeyCode[kb] end), "ToggleUIKeybind must be a valid KeyCode")
			overrideSetting("General", "hydrogenOpen", kb)
		elseif typeof(kb) == "EnumItem" and kb.EnumType == Enum.KeyCode then
			overrideSetting("General", "hydrogenOpen", kb.Name)
		else
			error("ToggleUIKeybind must be a string or KeyCode enum")
		end
	end

	ensureFolder(HydrogenFolder)
	Topbar.Title.Text = Settings.Name or "Hydrogen UI"
	Main.Size = UDim2.new(0, 420, 0, 100)
	Main.Visible = true
	Main.BackgroundTransparency = 1
	LoadingFrame.Title.Text = Settings.LoadingTitle or "Hydrogen UI"
	LoadingFrame.Subtitle.Text = Settings.LoadingSubtitle or "modification by samucarapo"

	if Settings.Icon and Settings.Icon ~= 0 and Topbar:FindFirstChild("Icon") then
		Topbar.Icon.Visible = true
		Topbar.Title.Position = UDim2.new(0, 47, 0.5, 0)
		local img, ro, rs = resolveIcon(Settings.Icon)
		Topbar.Icon.Image = img
		if ro then Topbar.Icon.ImageRectOffset = ro end
		if rs then Topbar.Icon.ImageRectSize = rs end
	end

	if Settings.Theme then
		local ok = pcall(ChangeTheme, Settings.Theme)
		if not ok then pcall(ChangeTheme, "Default") end
	end

	pcall(function()
		local cfg = Settings.ConfigurationSaving or {}
		CLegacyFileName = nil
		if not cfg.FileName then
			local placeId = tostring(game.PlaceId)
			local hubName = sanitizeFileName(Settings.Name or ""):gsub('[:<>"|?*]', ""):match("^%s*(.-)[%s%.]*$") or ""
			cfg.FileName = hubName ~= "" and (hubName .. "-" .. placeId) or placeId
			CLegacyFileName = placeId
		end
		CFileName = sanitizeFileName(cfg.FileName)
		if CFileName == "" then CFileName = tostring(game.PlaceId) end
		if cfg.FolderName then
			local folder = sanitizeFolderName(cfg.FolderName)
			if folder ~= "" then ConfigurationFolder = folder end
		end
		CEnabled = cfg.Enabled == true
		if CEnabled then ensureFolder(ConfigurationFolder) end
	end)

	makeDraggable(Main, Topbar, false, { dragOffset, dragOffsetMobile })
	if dragBar then
		dragBar.Position = UDim2.new(0.5, 0, 0.5, useMobileSizing and dragOffsetMobile or dragOffset)
		makeDraggable(Main, dragInteract, true, { dragOffset, dragOffsetMobile })
	end

	local Passthrough = not Settings.KeySystem
	if Settings.KeySystem and Settings.KeySettings then
		local ks = Settings.KeySettings
		local keys = type(ks.Key) == "table" and ks.Key or { ks.Key }
		local keyFileName = sanitizeFileName(ks.FileName or "HydrogenKey")
		local keyFile = HydrogenFolder .. "/Key System/" .. keyFileName .. ConfigurationExtension
		ensureFolder(HydrogenFolder .. "/Key System")

		if ks.GrabKeyFromSite then
			local fetched = {}
			for _, entry in ipairs(keys) do
				local ok, body = pcall(game.HttpGet, game, tostring(entry))
				if ok and type(body) == "string" and body ~= "" then
					table.insert(fetched, body:gsub("[%s\r\n]+", ""))
				else
					table.insert(fetched, entry)
				end
			end
			keys = fetched
		end

		if callSafely(isfile, keyFile) then
			local saved = callSafely(readfile, keyFile)
			if type(saved) == "string" then
				for _, k in ipairs(keys) do
					if saved == tostring(k) then Passthrough = true break end
				end
			end
		end

		if not Passthrough then
			local KeyUI = useStudio and script.Parent:FindFirstChild("Key") or game:GetObjects("rbxassetid://11380036235")[1]
			KeyUI.Enabled = true
			parentGui(KeyUI)
			local KeyMain = KeyUI.Main
			KeyMain.Title.Text = ks.Title or Settings.Name or "Hydrogen UI"
			KeyMain.Subtitle.Text = ks.Subtitle or "Key System"
			KeyMain.NoteMessage.Text = ks.Note or "Enter your key."

			local attempts = ks.MaxAttempts or 5
			KeyMain.Input.InputBox.FocusLost:Connect(function()
				local entered = KeyMain.Input.InputBox.Text
				if #entered == 0 then return end
				local valid = false
				for _, k in ipairs(keys) do
					if entered == tostring(k) then valid = true break end
				end
				if valid then
					Passthrough = true
					if ks.SaveKey then
						callSafely(writefile, keyFile, entered)
						HydrogenLibrary:Notify({ Title = "Key System", Content = "Key saved.", Duration = 4 })
					end
					KeyUI:Destroy()
				else
					if attempts <= 0 then
						Players.LocalPlayer:Kick("No attempts remaining.")
						return
					end
					attempts -= 1
					KeyMain.Input.InputBox.Text = ""
				end
			end)
			KeyMain.Hide.MouseButton1Click:Connect(function()
				KeyUI:Destroy()
				HydrogenLibrary:Destroy()
			end)
		end
	end

	if Settings.KeySystem then
		repeat task.wait() until Passthrough
		if hydrogenDestroyed then return end
	end

	Notifications.Template.Visible = false
	Notifications.Visible = true
	RootGui.Enabled = true

	task.wait(0.35)
	tween(Main, 0.5, { BackgroundTransparency = 0 })
	tween(Main.Shadow.Image, 0.5, { ImageTransparency = 0.6 })
	Elements.Template.LayoutOrder = 100000
	Elements.Template.Visible = false
	Elements.UIPageLayout.FillDirection = Enum.FillDirection.Horizontal
	Elements.UIPageLayout.ScrollWheelInputEnabled = false
	Elements.UIPageLayout.GamepadInputEnabled = false
	Elements.UIPageLayout.TouchInputEnabled = false
	TabList.Template.Visible = false

	task.wait(0.8)
	tween(Main, 0.5, { Size = useMobileSizing and UDim2.new(0, 500, 0, 275) or UDim2.new(0, 500, 0, 475) })
	Topbar.Visible = true
	Elements.Visible = true
	tween(Topbar, 0.5, { BackgroundTransparency = 0 })
	tween(Topbar.Title, 0.4, { TextTransparency = 0 })

	local FirstTab: string? = nil
	local Window = {}

	function Window:CreateTab(Name: string, Image: any, Ext: boolean?)
		local TabButton = TabList.Template:Clone()
		TabButton.Name = Name
		TabButton.Title.Text = Name
		TabButton.Parent = TabList
		TabButton.Size = UDim2.new(0, TabButton.Title.TextBounds.X + 30, 0, 30)
		if Image and Image ~= 0 then
			local img, ro, rs = resolveIcon(Image)
			TabButton.Image.Image = img
			if ro then TabButton.Image.ImageRectOffset = ro end
			if rs then TabButton.Image.ImageRectSize = rs end
			TabButton.Title.Position = UDim2.new(0, 37, 0.5, 0)
			TabButton.Image.Visible = true
			TabButton.Size = UDim2.new(0, TabButton.Title.TextBounds.X + 52, 0, 30)
		end
		TabButton.Visible = not Ext

		local TabPage = Elements.Template:Clone()
		TabPage.Name = Name
		TabPage.Visible = true
		TabPage.LayoutOrder = Ext and 10000 or #Elements:GetChildren()
		for _, child in ipairs(TabPage:GetChildren()) do
			if child:IsA("Frame") and child.Name ~= "Placeholder" then child:Destroy() end
		end
		TabPage.Parent = Elements

		if not FirstTab and not Ext then
			FirstTab = Name
			Elements.UIPageLayout.Animated = false
			Elements.UIPageLayout:JumpTo(TabPage)
			Elements.UIPageLayout.Animated = true
		end

		TabButton.Interact.MouseButton1Click:Connect(function()
			if Minimised then return end
			for _, other in ipairs(TabList:GetChildren()) do
				if other:IsA("Frame") and other.Name ~= "Template" and other.Name ~= "Placeholder" then
					local active = other == TabButton
					tween(other, 0.4, { BackgroundColor3 = active and SelectedTheme.TabBackgroundSelected or SelectedTheme.TabBackground, BackgroundTransparency = active and 0 or 0.7 })
					tween(other.Title, 0.4, { TextColor3 = active and SelectedTheme.SelectedTabTextColor or SelectedTheme.TabTextColor, TextTransparency = active and 0 or 0.2 })
					tween(other.Image, 0.4, { ImageColor3 = active and SelectedTheme.SelectedTabTextColor or SelectedTheme.TabTextColor, ImageTransparency = active and 0 or 0.2 })
				end
			end
			if Elements.UIPageLayout.CurrentPage ~= TabPage then Elements.UIPageLayout:JumpTo(TabPage) end
		end)

		local Tab = {}
		local hasSection = false

		function Tab:CreateSection(SectionName: string)
			if hasSection then
				local sp = Elements.Template.SectionSpacing:Clone()
				sp.Visible = true
				sp.Parent = TabPage
			end
			local sec = Elements.Template.SectionTitle:Clone()
			sec.Title.Text = SectionName
			sec.Visible = true
			sec.Parent = TabPage
			hasSection = true
			return { Set = function(_, t: string) sec.Title.Text = t end }
		end

		function Tab:CreateDivider()
			local d = Elements.Template.Divider:Clone()
			d.Visible = true
			d.Parent = TabPage
			return {
				Set = function(_, v: boolean)
					d.Visible = v
					d:SetAttribute("Hidden", not v)
				end,
			}
		end

		function Tab:CreateLabel(LabelText: string, Icon: any, Color: Color3?)
			local lbl = Elements.Template.Label:Clone()
			lbl.Title.Text = LabelText
			lbl.Visible = true
			lbl.Parent = TabPage
			lbl.BackgroundColor3 = Color or SelectedTheme.SecondaryElementBackground
			lbl.UIStroke.Color = Color or SelectedTheme.SecondaryElementStroke
			if Icon then
				local img, ro, rs = resolveIcon(Icon)
				lbl.Icon.Image = img
				if ro then lbl.Icon.ImageRectOffset = ro end
				if rs then lbl.Icon.ImageRectSize = rs end
				lbl.Icon.Visible = true
			end
			return { Set = function(_, t: string) lbl.Title.Text = t end }
		end

		function Tab:CreateParagraph(cfg)
			local p = Elements.Template.Paragraph:Clone()
			p.Title.Text = cfg.Title or ""
			p.Content.Text = cfg.Content or ""
			p.Visible = true
			p.Parent = TabPage
			return {
				Set = function(_, nextCfg)
					p.Title.Text = nextCfg.Title or p.Title.Text
					p.Content.Text = nextCfg.Content or p.Content.Text
				end,
			}
		end

		function Tab:CreateButton(cfg)
			local btn = Elements.Template.Button:Clone()
			btn.Name = cfg.Name
			btn.Title.Text = cfg.Name
			btn.Visible = true
			btn.Parent = TabPage
			btn.Interact.MouseButton1Click:Connect(function()
				local ok, err = pcall(cfg.Callback)
				if hydrogenDestroyed then return end
				if not ok then
					btn.Title.Text = "Callback Error"
					warn("Hydrogen | Button error:", cfg.Name, err)
					task.wait(0.5)
					btn.Title.Text = cfg.Name
				elseif not cfg.Ext then
					SaveConfiguration()
				end
			end)
			return { Set = function(_, t: string) btn.Title.Text = t; btn.Name = t end }
		end

		function Tab:CreateToggle(cfg)
			local tgl = Elements.Template.Toggle:Clone()
			tgl.Name = cfg.Name
			tgl.Title.Text = cfg.Name
			tgl.Visible = true
			tgl.Parent = TabPage
			cfg.CurrentValue = cfg.CurrentValue == true

			local function applyState(v: boolean)
				cfg.CurrentValue = v
				tween(tgl.Switch.Indicator, 0.35, {
					Position = v and UDim2.new(1, -20, 0.5, 0) or UDim2.new(1, -40, 0.5, 0),
					BackgroundColor3 = v and SelectedTheme.ToggleEnabled or SelectedTheme.ToggleDisabled,
				})
			end
			applyState(cfg.CurrentValue)

			tgl.Interact.MouseButton1Click:Connect(function()
				applyState(not cfg.CurrentValue)
				if not cfg.Ext then SaveConfiguration() end
				local ok, err = pcall(cfg.Callback, cfg.CurrentValue)
				if not ok then warn("Hydrogen | Toggle error:", cfg.Name, err) end
			end)

			function cfg:Set(v: boolean)
				applyState(v == true)
				if not cfg.Ext then SaveConfiguration() end
				pcall(cfg.Callback, cfg.CurrentValue)
			end

			if not cfg.Ext and Settings.ConfigurationSaving and Settings.ConfigurationSaving.Enabled and cfg.Flag then
				registerFlag(cfg)
			end
			return cfg
		end

		function Tab:CreateSlider(cfg)
			local sld = Elements.Template.Slider:Clone()
			sld.Name = cfg.Name
			sld.Title.Text = cfg.Name
			sld.Visible = true
			sld.Parent = TabPage
			local dragging = false
			local minV, maxV = cfg.Range[1], cfg.Range[2]
			local inc = cfg.Increment or 1

			local function applyVal(val: number)
				val = math.clamp(math.floor(val / inc + 0.5) * inc, minV, maxV)
				cfg.CurrentValue = val
				local ratio = (maxV > minV) and ((val - minV) / (maxV - minV)) or 0
				sld.Main.Progress.Size = UDim2.new(math.clamp(ratio, 0.02, 1), 0, 1, 0)
				sld.Main.Information.Text = tostring(val) .. (cfg.Suffix and (" " .. cfg.Suffix) or "")
			end
			applyVal(cfg.CurrentValue or minV)

			sld.Main.Interact.InputBegan:Connect(function(inp)
				if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
					dragging = true
				end
			end)
			local endConn = UserInputService.InputEnded:Connect(function(inp)
				if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
					dragging = false
				end
			end)
			local stepConn = RunService.RenderStepped:Connect(function()
				if not dragging then return end
				local x = math.clamp(UserInputService:GetMouseLocation().X - sld.Main.AbsolutePosition.X, 0, sld.Main.AbsoluteSize.X)
				local prev = cfg.CurrentValue
				applyVal(minV + (x / math.max(sld.Main.AbsoluteSize.X, 1)) * (maxV - minV))
				if cfg.CurrentValue ~= prev then
					if not cfg.Ext then SaveConfiguration() end
					pcall(cfg.Callback, cfg.CurrentValue)
				end
			end)
			sld.Destroying:Connect(function() endConn:Disconnect(); stepConn:Disconnect() end)

			function cfg:Set(val: number)
				applyVal(val)
				if not cfg.Ext then SaveConfiguration() end
				pcall(cfg.Callback, cfg.CurrentValue)
			end
			if Settings.ConfigurationSaving and Settings.ConfigurationSaving.Enabled and cfg.Flag then
				registerFlag(cfg)
			end
			return cfg
		end

		function Tab:CreateInput(cfg)
			local inp = Elements.Template.Input:Clone()
			inp.Name = cfg.Name
			inp.Title.Text = cfg.Name
			inp.InputFrame.InputBox.Text = cfg.CurrentValue or ""
			inp.InputFrame.InputBox.PlaceholderText = cfg.PlaceholderText or ""
			inp.Visible = true
			inp.Parent = TabPage

			inp.InputFrame.InputBox.FocusLost:Connect(function()
				cfg.CurrentValue = inp.InputFrame.InputBox.Text
				if not cfg.Ext then SaveConfiguration() end
				pcall(cfg.Callback, cfg.CurrentValue)
				if cfg.RemoveTextAfterFocusLost then inp.InputFrame.InputBox.Text = "" end
			end)

			function cfg:Set(text: string)
				inp.InputFrame.InputBox.Text = text
				cfg.CurrentValue = text
				if not cfg.Ext then SaveConfiguration() end
				pcall(cfg.Callback, text)
			end
			if Settings.ConfigurationSaving and Settings.ConfigurationSaving.Enabled and cfg.Flag then
				registerFlag(cfg)
			end
			return cfg
		end

		function Tab:CreateDropdown(cfg)
			local dd = Elements.Template.Dropdown:Clone()
			dd.Name = cfg.Name
			dd.Title.Text = cfg.Name
			dd.Visible = true
			dd.Parent = TabPage
			dd.List.Visible = false

			if type(cfg.CurrentOption) == "string" then cfg.CurrentOption = { cfg.CurrentOption } end
			cfg.CurrentOption = cfg.CurrentOption or {}
			local function refreshLabel()
				if cfg.MultipleOptions then
					dd.Selected.Text = #cfg.CurrentOption == 0 and "None" or (#cfg.CurrentOption == 1 and cfg.CurrentOption[1] or "Various")
				else
					dd.Selected.Text = cfg.CurrentOption[1] or "None"
				end
			end
			refreshLabel()

			local function buildOptions()
				for _, child in ipairs(dd.List:GetChildren()) do
					if child:IsA("Frame") and child.Name ~= "Placeholder" and child.Name ~= "Template" then child:Destroy() end
				end
				for _, opt in ipairs(cfg.Options or {}) do
					local item = dd.List.Template:Clone()
					item.Name = opt
					item.Title.Text = opt
					item.Visible = true
					item.Parent = dd.List
					item.Interact.MouseButton1Click:Connect(function()
						if cfg.MultipleOptions then
							local idx = table.find(cfg.CurrentOption, opt)
							if idx then table.remove(cfg.CurrentOption, idx) else table.insert(cfg.CurrentOption, opt) end
						else
							cfg.CurrentOption = { opt }
						end
						refreshLabel()
						if not cfg.Ext then SaveConfiguration() end
						task.spawn(pcall, cfg.Callback, cfg.CurrentOption)
						if not cfg.MultipleOptions then dd.List.Visible = false end
					end)
				end
			end
			buildOptions()

			dd.Interact.MouseButton1Click:Connect(function()
				dd.List.Visible = not dd.List.Visible
				tween(dd, 0.35, { Size = dd.List.Visible and UDim2.new(1, -10, 0, 180) or UDim2.new(1, -10, 0, 45) })
			end)

			function cfg:Set(nextOpt)
				cfg.CurrentOption = type(nextOpt) == "string" and { nextOpt } or (nextOpt or {})
				refreshLabel()
				pcall(cfg.Callback, cfg.CurrentOption)
			end
			function cfg:Refresh(opts)
				cfg.Options = opts
				buildOptions()
			end
			if Settings.ConfigurationSaving and Settings.ConfigurationSaving.Enabled and cfg.Flag then
				registerFlag(cfg)
			end
			return cfg
		end

		function Tab:CreateKeybind(cfg)
			local kb = Elements.Template.Keybind:Clone()
			kb.Name = cfg.Name
			kb.Title.Text = cfg.Name
			kb.KeybindFrame.KeybindBox.Text = cfg.CurrentKeybind or "None"
			kb.Visible = true
			kb.Parent = TabPage

			local listening = false
			kb.KeybindFrame.KeybindBox.Focused:Connect(function() listening = true; kb.KeybindFrame.KeybindBox.Text = "" end)
			kb.KeybindFrame.KeybindBox.FocusLost:Connect(function()
				listening = false
				if kb.KeybindFrame.KeybindBox.Text == "" then kb.KeybindFrame.KeybindBox.Text = cfg.CurrentKeybind or "None" end
			end)

			local conn = UserInputService.InputBegan:Connect(function(inp, processed)
				if hydrogenDestroyed then return end
				if listening and inp.KeyCode ~= Enum.KeyCode.Unknown then
					local name = inp.KeyCode.Name
					cfg.CurrentKeybind = name
					kb.KeybindFrame.KeybindBox.Text = name
					kb.KeybindFrame.KeybindBox:ReleaseFocus()
					if not cfg.Ext then SaveConfiguration() end
					if cfg.CallOnChange then cfg.Callback(name) end
				elseif not cfg.CallOnChange and not processed and cfg.CurrentKeybind and inp.KeyCode == Enum.KeyCode[cfg.CurrentKeybind] then
					pcall(cfg.Callback)
				end
			end)
			table.insert(keybindConnections, conn)

			function cfg:Set(nextKey)
				cfg.CurrentKeybind = tostring(nextKey)
				kb.KeybindFrame.KeybindBox.Text = cfg.CurrentKeybind
				if not cfg.Ext then SaveConfiguration() end
				if cfg.CallOnChange then cfg.Callback(cfg.CurrentKeybind) end
			end
			if Settings.ConfigurationSaving and Settings.ConfigurationSaving.Enabled and cfg.Flag then
				registerFlag(cfg)
			end
			return cfg
		end

		function Tab:CreateColorPicker(cfg)
			cfg.Type = "ColorPicker"
			local cp = Elements.Template.ColorPicker:Clone()
			cp.Name = cfg.Name
			cp.Title.Text = cfg.Name
			cp.Visible = true
			cp.Parent = TabPage
			cfg.Color = cfg.Color or Color3.fromRGB(255, 255, 255)
			cp.CPBackground.Display.BackgroundColor3 = cfg.Color

			function cfg:Set(rgb: Color3)
				cfg.Color = rgb
				cp.CPBackground.Display.BackgroundColor3 = rgb
				if not cfg.Ext then SaveConfiguration() end
				pcall(cfg.Callback, rgb)
			end
			if Settings.ConfigurationSaving and Settings.ConfigurationSaving.Enabled and cfg.Flag then
				registerFlag(cfg)
			end
			return cfg
		end

		return Tab
	end

	function Window.ModifyTheme(theme)
		local ok = pcall(ChangeTheme, theme)
		if not ok then
			HydrogenLibrary:Notify({ Title = "Theme Error", Content = "Theme not found.", Duration = 4 })
		else
			HydrogenLibrary:Notify({ Title = "Hydrogen UI", Content = "Theme updated.", Duration = 3 })
		end
	end

	pcall(createSettings, Window)
	task.delay(4, function()
		if not globalLoaded then HydrogenLibrary:LoadConfiguration() end
	end)
	return Window
end

function HydrogenLibrary:SetVisibility(visible: boolean)
	if Debounce then return end
	Hidden = not visible
	if visible then Unhide() else Hide(false) end
end

function HydrogenLibrary:IsVisible(): boolean
	return not Hidden
end

function HydrogenLibrary:Destroy()
	hydrogenDestroyed = true
	disconnectAll(keybindConnections)
	if RootGui then RootGui:Destroy() end
end

function HydrogenLibrary:LoadConfiguration()
	if CEnabled and CFileName and isfile then
		local path = ConfigurationFolder .. "/" .. CFileName .. ConfigurationExtension
		if CLegacyFileName and not callSafely(isfile, path) then
			local legacy = ConfigurationFolder .. "/" .. CLegacyFileName .. ConfigurationExtension
			if callSafely(isfile, legacy) then path = legacy end
		end
		if callSafely(isfile, path) then
			local content = callSafely(readfile, path)
			if type(content) == "string" then
				if LoadConfiguration(content) then
					HydrogenLibrary:Notify({ Title = "Hydrogen UI", Content = "Configuration loaded.", Duration = 4 })
				end
			end
		end
	end
	globalLoaded = true
end

Topbar.ChangeSize.MouseButton1Click:Connect(function()
	if Debounce then return end
	Minimised = not Minimised
	if Minimised then Minimise() else Maximise() end
end)

Topbar.Search.MouseButton1Click:Connect(function()
	if searchOpen then closeSearch() else openSearch() end
end)

Main.Search.Input:GetPropertyChangedSignal("Text"):Connect(function()
	local q = Main.Search.Input.Text:lower()
	local page = Elements.UIPageLayout.CurrentPage
	if not page then return end
	for _, el in ipairs(page:GetChildren()) do
		if el:IsA("Frame") and el.Name ~= "Placeholder" and el.Name ~= "SectionTitle" then
			el.Visible = (#q == 0) and (not el:GetAttribute("Hidden")) or (el.Name:lower():find(q, 1, true) ~= nil)
		end
	end
end)

if Topbar:FindFirstChild("Settings") then
	Topbar.Settings.MouseButton1Click:Connect(function()
		if searchOpen then closeSearch() end
		local sPage = Elements:FindFirstChild("Hydrogen Settings")
		if sPage then Elements.UIPageLayout:JumpTo(sPage) end
	end)
end

Topbar.Hide.MouseButton1Click:Connect(function()
	HydrogenLibrary:SetVisibility(Hidden)
end)

table.insert(keybindConnections, UserInputService.InputBegan:Connect(function(inp, processed)
	if hydrogenDestroyed or processed or Debounce then return end
	local openKey = tostring(getSetting("General", "hydrogenOpen"))
	if inp.KeyCode == Enum.KeyCode[openKey] then
		HydrogenLibrary:SetVisibility(Hidden)
	end
end))

if MPrompt and MPrompt:FindFirstChild("Interact") then
	MPrompt.Interact.MouseButton1Click:Connect(function()
		if not Debounce and Hidden then HydrogenLibrary:SetVisibility(true) end
	end)
end

return HydrogenLibrary
