-- HydrogenBundle.lua v2.2 — Complete Single-File Roblox LuaU Executor UI Library
local HydrogenBundle = {}

local Modules = {}
local Cache = {}

local function requireModule(name: string)
	if Cache[name] ~= nil then
		return Cache[name]
	end
	local factory = Modules[name]
	assert(factory, ("[Hydrogen] Missing internal module: %s"):format(tostring(name)))
	local loaded = factory()
	Cache[name] = loaded
	return loaded
end

-- ============================================================================
-- Compatibility.lua
-- ============================================================================
Modules["Compatibility"] = function()
	local Players = game:GetService("Players")
	local CoreGui = game:GetService("CoreGui")
	local HttpService = game:GetService("HttpService")
	local UserInputService = game:GetService("UserInputService")
	local ContextActionService = game:GetService("ContextActionService")
	local TweenService = game:GetService("TweenService")
	local RunService = game:GetService("RunService")

	local Compatibility = {}

	local function safeGlobal(name: string)
		local ok, val = pcall(function()
			return rawget(_G, name)
		end)
		if ok and val ~= nil then
			return val
		end
		if type(getgenv) == "function" then
			local okEnv, env = pcall(getgenv)
			if okEnv and type(env) == "table" and env[name] ~= nil then
				return env[name]
			end
		end
		return nil
	end

	local envTable = nil
	if type(getgenv) == "function" then
		local ok, res = pcall(getgenv)
		if ok and type(res) == "table" then
			envTable = res
		end
	end

	local function resolveFn(name: string)
		local fn = safeGlobal(name)
		if type(fn) == "function" then
			return fn
		end
		local ok, direct = pcall(function()
			return (getfenv and getfenv(0) and getfenv(0)[name]) or nil
		end)
		if ok and type(direct) == "function" then
			return direct
		end
		return nil
	end

	Compatibility.Capabilities = {
		getgenv = type(getgenv) == "function",
		gethui = resolveFn("gethui") ~= nil,
		getcustomasset = resolveFn("getcustomasset") ~= nil,
		writefile = resolveFn("writefile") ~= nil,
		readfile = resolveFn("readfile") ~= nil,
		isfile = resolveFn("isfile") ~= nil,
		isfolder = resolveFn("isfolder") ~= nil,
		makefolder = resolveFn("makefolder") ~= nil,
		listfiles = resolveFn("listfiles") ~= nil,
		delfile = resolveFn("delfile") ~= nil,
		request = resolveFn("request") ~= nil or resolveFn("http_request") ~= nil,
		identifyexecutor = resolveFn("identifyexecutor") ~= nil or resolveFn("getexecutorname") ~= nil,
	}

	function Compatibility.GetEnv()
		return envTable or _G
	end

	function Compatibility.IdentifyExecutor(): (string, string)
		local fn = resolveFn("identifyexecutor") or resolveFn("getexecutorname")
		if fn then
			local ok, name, version = pcall(fn)
			if ok and type(name) == "string" then
				return name, tostring(version or "")
			end
		end
		return "StandardClient", ""
	end

	function Compatibility.GetGuiParent(): Instance
		local huiFn = resolveFn("gethui")
		if huiFn then
			local ok, container = pcall(huiFn)
			if ok and typeof(container) == "Instance" then
				return container
			end
		end
		local okCore, core = pcall(function()
			return CoreGui
		end)
		if okCore and core then
			local okTest = pcall(function()
				local probe = Instance.new("Folder")
				probe.Parent = core
				probe:Destroy()
			end)
			if okTest then
				return core
			end
		end
		local player = Players.LocalPlayer
		if player then
			return player:WaitForChild("PlayerGui")
		end
		error("[Hydrogen] Unable to resolve a valid GUI parent container.")
	end

	function Compatibility.GetCustomAsset(path: string): string
		if type(path) ~= "string" or path == "" then
			return ""
		end
		if path:match("^rbxassetid://") or path:match("^rbxthumb://") then
			return path
		end
		local fn = resolveFn("getcustomasset")
		if fn then
			local ok, asset = pcall(fn, path)
			if ok and type(asset) == "string" then
				return asset
			end
		end
		return path
	end

	function Compatibility.HasFileAPI(): boolean
		return Compatibility.Capabilities.writefile and Compatibility.Capabilities.readfile
	end

	function Compatibility.IsFolder(path: string): boolean
		local fn = resolveFn("isfolder")
		if fn then
			local ok, res = pcall(fn, path)
			if ok then
				return not not res
			end
		end
		return false
	end

	function Compatibility.MakeFolder(path: string): (boolean, string?)
		local fn = resolveFn("makefolder")
		if not fn then
			return false, "makefolder is not supported by this executor."
		end
		local ok, err = pcall(fn, path)
		if not ok then
			return false, tostring(err)
		end
		return true, nil
	end

	function Compatibility.IsFile(path: string): boolean
		local fn = resolveFn("isfile")
		if fn then
			local ok, res = pcall(fn, path)
			if ok then
				return not not res
			end
		end
		local readFn = resolveFn("readfile")
		if readFn then
			return (pcall(readFn, path))
		end
		return false
	end

	function Compatibility.ReadFile(path: string): (boolean, string)
		local fn = resolveFn("readfile")
		if not fn then
			return false, "readfile is not supported by this executor."
		end
		local ok, res = pcall(fn, path)
		if not ok then
			return false, tostring(res)
		end
		return true, tostring(res)
	end

	function Compatibility.WriteFile(path: string, content: string): (boolean, string?)
		local fn = resolveFn("writefile")
		if not fn then
			return false, "writefile is not supported by this executor."
		end
		local ok, err = pcall(fn, path, content)
		if not ok then
			return false, tostring(err)
		end
		return true, nil
	end

	function Compatibility.DeleteFile(path: string): (boolean, string?)
		local fn = resolveFn("delfile")
		if not fn then
			return false, "delfile is not supported by this executor."
		end
		local ok, err = pcall(fn, path)
		if not ok then
			return false, tostring(err)
		end
		return true, nil
	end

	function Compatibility.ListFiles(folder: string): (boolean, { string })
		local fn = resolveFn("listfiles")
		if not fn then
			return false, {}
		end
		local ok, list = pcall(fn, folder)
		if not ok or type(list) ~= "table" then
			return false, {}
		end
		local out = {}
		for _, item in ipairs(list) do
			table.insert(out, tostring(item))
		end
		return true, out
	end

	Compatibility.Services = {
		Players = Players,
		CoreGui = CoreGui,
		HttpService = HttpService,
		UserInputService = UserInputService,
		ContextActionService = ContextActionService,
		TweenService = TweenService,
		RunService = RunService,
	}

	return Compatibility
end

-- ============================================================================
-- Utilities.lua
-- ============================================================================
Modules["Utilities"] = function()
	local HttpService = game:GetService("HttpService")
	local Utilities = {}

	function Utilities.SanitizeForJSON(value: any, seen: { [any]: boolean }?): any
		local t = typeof(value)
		if t == "string" or t == "number" or t == "boolean" or t == "nil" then
			return value
		end
		if t == "Color3" then
			return { __type = "Color3", r = math.round(value.R * 255), g = math.round(value.G * 255), b = math.round(value.B * 255) }
		end
		if t == "EnumItem" then
			return { __type = "EnumItem", enum = tostring(value.EnumType), name = value.Name }
		end
		if t == "table" then
			seen = seen or {}
			if seen[value] then
				return nil
			end
			seen[value] = true
			local out = {}
			for k, v in pairs(value) do
				if type(k) == "string" or type(k) == "number" then
					local clean = Utilities.SanitizeForJSON(v, seen)
					if clean ~= nil then
						out[tostring(k)] = clean
					end
				end
			end
			seen[value] = nil
			return out
		end
		return nil
	end

	function Utilities.EncodeJSON(tbl: any): (boolean, string)
		local ok, encoded = pcall(function()
			return HttpService:JSONEncode(Utilities.SanitizeForJSON(tbl))
		end)
		return ok, tostring(encoded)
	end

	function Utilities.DecodeJSON(raw: string): (boolean, any)
		if type(raw) ~= "string" or raw == "" then
			return false, "Empty JSON payload."
		end
		local ok, decoded = pcall(function()
			return HttpService:JSONDecode(raw)
		end)
		if not ok or type(decoded) ~= "table" then
			return false, "Invalid JSON payload."
		end
		return true, decoded
	end

	function Utilities.Clamp(n: number, minVal: number, maxVal: number): number
		if n < minVal then return minVal end
		if n > maxVal then return maxVal end
		return n
	end

	function Utilities.RoundToIncrement(value: number, increment: number): number
		if not increment or increment <= 0 then return value end
		return math.round(value / increment) * increment
	end

	function Utilities.Color3ToHex(color: Color3): string
		return ("#%02X%02X%02X"):format(
			Utilities.Clamp(math.round(color.R * 255), 0, 255),
			Utilities.Clamp(math.round(color.G * 255), 0, 255),
			Utilities.Clamp(math.round(color.B * 255), 0, 255)
		)
	end

	function Utilities.HexToColor3(hex: string): Color3?
		if type(hex) ~= "string" then return nil end
		local clean = hex:gsub("^#", "")
		if #clean ~= 6 or clean:match("[^0-9A-Fa-f]") then return nil end
		local r, g, b = tonumber(clean:sub(1, 2), 16), tonumber(clean:sub(3, 4), 16), tonumber(clean:sub(5, 6), 16)
		if r and g and b then
			return Color3.fromRGB(r, g, b)
		end
		return nil
	end

	function Utilities.ParseKeyCode(key: any): Enum.KeyCode?
		if typeof(key) == "EnumItem" and key.EnumType == Enum.KeyCode then
			return key
		end
		if type(key) == "string" then
			local ok, enumVal = pcall(function()
				return (Enum.KeyCode :: any)[key]
			end)
			if ok and typeof(enumVal) == "EnumItem" then
				return enumVal
			end
		end
		return nil
	end

	function Utilities.AddCorner(parent: Instance, radius: number): UICorner
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, radius)
		c.Parent = parent
		return c
	end

	function Utilities.AddStroke(parent: Instance, color: Color3, thickness: number?, transparency: number?): UIStroke
		local s = Instance.new("UIStroke")
		s.Color = color
		s.Thickness = thickness or 1
		s.Transparency = transparency or 0
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		s.Parent = parent
		return s
	end

	function Utilities.AddPadding(parent: Instance, top: number, bottom: number?, left: number?, right: number?): UIPadding
		local p = Instance.new("UIPadding")
		p.PaddingTop = UDim.new(0, top)
		p.PaddingBottom = UDim.new(0, bottom or top)
		p.PaddingLeft = UDim.new(0, left or top)
		p.PaddingRight = UDim.new(0, right or top)
		p.Parent = parent
		return p
	end

	function Utilities.AddDropShadow(parent: Instance)
		local shadow = Instance.new("ImageLabel")
		shadow.Name = "DropShadow"
		shadow.AnchorPoint = Vector2.new(0.5, 0.5)
		shadow.Position = UDim2.new(0.5, 0, 0.5, 4)
		shadow.Size = UDim2.new(1, 32, 1, 32)
		shadow.BackgroundTransparency = 1
		shadow.Image = "rbxassetid://6014261993"
		shadow.ImageColor3 = Color3.new(0, 0, 0)
		shadow.ImageTransparency = 0.45
		shadow.ScaleType = Enum.ScaleType.Slice
		shadow.SliceCenter = Rect.new(49, 49, 450, 450)
		shadow.ZIndex = -1
		shadow.Parent = parent
		return shadow
	end

	return Utilities
end

-- ============================================================================
-- Themes.lua
-- ============================================================================
Modules["Themes"] = function()
	local Themes = {}

	Themes.BuiltIn = {
		Dark = {
			Background = Color3.fromRGB(13, 14, 18),
			SecondaryBackground = Color3.fromRGB(20, 22, 28),
			CardHover = Color3.fromRGB(27, 30, 38),
			Accent = Color3.fromRGB(38, 194, 163),
			Text = Color3.fromRGB(242, 245, 249),
			SecondaryText = Color3.fromRGB(142, 151, 168),
			Border = Color3.fromRGB(38, 42, 54),
		},
		Light = {
			Background = Color3.fromRGB(244, 246, 250),
			SecondaryBackground = Color3.fromRGB(255, 255, 255),
			CardHover = Color3.fromRGB(238, 242, 248),
			Accent = Color3.fromRGB(14, 116, 214),
			Text = Color3.fromRGB(24, 28, 34),
			SecondaryText = Color3.fromRGB(98, 108, 122),
			Border = Color3.fromRGB(210, 216, 226),
		},
		Midnight = {
			Background = Color3.fromRGB(8, 11, 19),
			SecondaryBackground = Color3.fromRGB(14, 20, 34),
			CardHover = Color3.fromRGB(20, 29, 48),
			Accent = Color3.fromRGB(56, 189, 248),
			Text = Color3.fromRGB(230, 236, 245),
			SecondaryText = Color3.fromRGB(122, 140, 170),
			Border = Color3.fromRGB(28, 38, 58),
		},
		Ocean = {
			Background = Color3.fromRGB(9, 21, 29),
			SecondaryBackground = Color3.fromRGB(14, 33, 44),
			CardHover = Color3.fromRGB(20, 46, 61),
			Accent = Color3.fromRGB(20, 184, 166),
			Text = Color3.fromRGB(232, 252, 250),
			SecondaryText = Color3.fromRGB(130, 177, 186),
			Border = Color3.fromRGB(26, 63, 79),
		},
		Crimson = {
			Background = Color3.fromRGB(18, 10, 13),
			SecondaryBackground = Color3.fromRGB(28, 16, 20),
			CardHover = Color3.fromRGB(39, 22, 28),
			Accent = Color3.fromRGB(239, 68, 68),
			Text = Color3.fromRGB(254, 242, 242),
			SecondaryText = Color3.fromRGB(185, 145, 152),
			Border = Color3.fromRGB(62, 26, 35),
		},
		Emerald = {
			Background = Color3.fromRGB(10, 18, 15),
			SecondaryBackground = Color3.fromRGB(15, 28, 23),
			CardHover = Color3.fromRGB(21, 39, 32),
			Accent = Color3.fromRGB(16, 185, 129),
			Text = Color3.fromRGB(236, 253, 245),
			SecondaryText = Color3.fromRGB(134, 173, 156),
			Border = Color3.fromRGB(28, 56, 45),
		},
		Purple = {
			Background = Color3.fromRGB(15, 12, 22),
			SecondaryBackground = Color3.fromRGB(24, 19, 36),
			CardHover = Color3.fromRGB(33, 26, 49),
			Accent = Color3.fromRGB(130, 10, 209),
			Text = Color3.fromRGB(245, 242, 255),
			SecondaryText = Color3.fromRGB(162, 150, 194),
			Border = Color3.fromRGB(52, 39, 79),
		},
	}

	function Themes.Resolve(themeOrTable: any): (table, string)
		if type(themeOrTable) == "table" then
			local base = Themes.BuiltIn.Dark
			return {
				Background = themeOrTable.Background or base.Background,
				SecondaryBackground = themeOrTable.SecondaryBackground or base.SecondaryBackground,
				CardHover = themeOrTable.CardHover or themeOrTable.SecondaryBackground or base.CardHover,
				Accent = themeOrTable.Accent or base.Accent,
				Text = themeOrTable.Text or base.Text,
				SecondaryText = themeOrTable.SecondaryText or base.SecondaryText,
				Border = themeOrTable.Border or base.Border,
			}, "Custom"
		end
		local name = tostring(themeOrTable or "Dark")
		local found = Themes.BuiltIn[name]
		if found then
			return table.clone(found), name
		end
		return table.clone(Themes.BuiltIn.Dark), "Dark"
	end

	return Themes
end

-- ============================================================================
-- Animations.lua
-- ============================================================================
Modules["Animations"] = function()
	local TweenService = game:GetService("TweenService")
	local Animations = { Enabled = true, ActiveTweens = {} }

	function Animations.Tween(instance: Instance, info: TweenInfo, goals: { [string]: any })
		if not instance or not instance.Parent then return nil end
		if not Animations.Enabled then
			for prop, val in pairs(goals) do
				pcall(function() (instance :: any)[prop] = val end)
			end
			return nil
		end
		local ok, tween = pcall(function()
			return TweenService:Create(instance, info, goals)
		end)
		if not ok or not tween then return nil end
		table.insert(Animations.ActiveTweens, tween)
		tween.Completed:Connect(function()
			local idx = table.find(Animations.ActiveTweens, tween)
			if idx then table.remove(Animations.ActiveTweens, idx) end
			tween:Destroy()
		end)
		tween:Play()
		return tween
	end

	function Animations.Fast(instance: Instance, goals: { [string]: any })
		return Animations.Tween(instance, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goals)
	end

	function Animations.Smooth(instance: Instance, goals: { [string]: any })
		return Animations.Tween(instance, TweenInfo.new(0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), goals)
	end

	function Animations.Linear(instance: Instance, duration: number, goals: { [string]: any })
		return Animations.Tween(instance, TweenInfo.new(duration, Enum.EasingStyle.Linear, Enum.EasingDirection.Out), goals)
	end

	function Animations.Cleanup()
		for _, tween in ipairs(Animations.ActiveTweens) do
			pcall(function()
				tween:Cancel()
				tween:Destroy()
			end)
		end
		table.clear(Animations.ActiveTweens)
	end

	return Animations
end

-- ============================================================================
-- Localization.lua
-- ============================================================================
Modules["Localization"] = function()
	local Localization = {
		Locale = "en",
		CustomTranslator = nil,
		Dictionaries = {
			["en"] = {
				["Settings"] = "Settings", ["Close"] = "Close", ["Minimize"] = "Minimize",
				["Search"] = "Search...", ["Save"] = "Save", ["Load"] = "Load",
				["Reset"] = "Reset", ["Delete"] = "Delete", ["Clear"] = "Clear",
				["Press key..."] = "Press key...", ["None"] = "None",
			},
			["pt-br"] = {
				["Settings"] = "Configurações", ["Close"] = "Fechar", ["Minimize"] = "Minimizar",
				["Search"] = "Pesquisar...", ["Save"] = "Salvar", ["Load"] = "Carregar",
				["Reset"] = "Redefinir", ["Delete"] = "Excluir", ["Clear"] = "Limpar",
				["Press key..."] = "Pressione tecla...", ["None"] = "Nenhum",
			},
			["es"] = {
				["Settings"] = "Configuración", ["Close"] = "Cerrar", ["Minimize"] = "Minimizar",
				["Search"] = "Buscar...", ["Save"] = "Guardar", ["Load"] = "Cargar",
				["Reset"] = "Restablecer", ["Delete"] = "Eliminar", ["Clear"] = "Limpiar",
				["Press key..."] = "Pulsa tecla...", ["None"] = "Ninguno",
			},
		},
		Listeners = {},
	}

	function Localization:SetLocale(localeId: string)
		if type(localeId) ~= "string" or localeId == "" then return end
		self.Locale = string.lower(localeId)
		for _, fn in ipairs(self.Listeners) do task.spawn(fn, self.Locale) end
	end

	function Localization:SetTranslator(fn: ((string) -> string)?)
		self.CustomTranslator = fn
		for _, cb in ipairs(self.Listeners) do task.spawn(cb, self.Locale) end
	end

	function Localization:RegisterTranslations(tableMap: { [string]: { [string]: string } })
		if type(tableMap) ~= "table" then return end
		for locale, entries in pairs(tableMap) do
			local key = string.lower(tostring(locale))
			self.Dictionaries[key] = self.Dictionaries[key] or {}
			if type(entries) == "table" then
				for k, v in pairs(entries) do self.Dictionaries[key][k] = v end
			end
		end
		for _, cb in ipairs(self.Listeners) do task.spawn(cb, self.Locale) end
	end

	function Localization:Translate(key: string): string
		if type(self.CustomTranslator) == "function" then
			local ok, translated = pcall(self.CustomTranslator, key)
			if ok and type(translated) == "string" and translated ~= "" then return translated end
		end
		local dict = self.Dictionaries[self.Locale]
		if dict and dict[key] then return dict[key] end
		local fallback = self.Dictionaries["en"]
		if fallback and fallback[key] then return fallback[key] end
		return key
	end

	function Localization:OnLocaleChanged(fn: (string) -> ())
		table.insert(self.Listeners, fn)
		return function()
			local idx = table.find(self.Listeners, fn)
			if idx then table.remove(self.Listeners, idx) end
		end
	end

	return Localization
end

-- ============================================================================
-- InputManager.lua
-- ============================================================================
Modules["InputManager"] = function()
	local UserInputService = game:GetService("UserInputService")
	local InputManager = {
		Bindings = {},
		Connections = {},
		CapturingCallback = nil,
		ActiveInputLock = false,
	}

	function InputManager:Init()
		if #self.Connections > 0 then return end
		table.insert(self.Connections, UserInputService.InputBegan:Connect(function(input, gameProcessed)
			if type(self.CapturingCallback) == "function" then
				if input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode ~= Enum.KeyCode.Unknown then
					local cb = self.CapturingCallback
					self.CapturingCallback = nil
					cb(input.KeyCode)
				end
				return
			end
			if gameProcessed or self.ActiveInputLock then return end
			if input.UserInputType == Enum.UserInputType.Keyboard then
				for _, bind in pairs(self.Bindings) do
					if bind.KeyCode == input.KeyCode then
						if bind.Mode == "Hold" then
							bind.State = true
							pcall(bind.Callback, true)
						else
							bind.State = not bind.State
							pcall(bind.Callback, bind.State)
						end
					end
				end
			end
		end))
		table.insert(self.Connections, UserInputService.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Keyboard then
				for _, bind in pairs(self.Bindings) do
					if bind.KeyCode == input.KeyCode and bind.Mode == "Hold" and bind.State then
						bind.State = false
						pcall(bind.Callback, false)
					end
				end
			end
		end))
	end

	function InputManager:RegisterKeybind(id: string, keyCode: Enum.KeyCode, mode: string, callback: (boolean) -> ())
		self:Init()
		local conflicts = {}
		for existingId, bind in pairs(self.Bindings) do
			if existingId ~= id and bind.KeyCode == keyCode then table.insert(conflicts, existingId) end
		end
		self.Bindings[id] = { Id = id, KeyCode = keyCode, Mode = mode or "Toggle", State = false, Callback = callback }
		return conflicts
	end

	function InputManager:Rebind(id: string, newKeyCode: Enum.KeyCode)
		local bind = self.Bindings[id]
		if not bind then return {} end
		bind.KeyCode = newKeyCode
		bind.State = false
		local conflicts = {}
		for existingId, other in pairs(self.Bindings) do
			if existingId ~= id and other.KeyCode == newKeyCode then table.insert(conflicts, existingId) end
		end
		return conflicts
	end

	function InputManager:Unregister(id: string)
		self.Bindings[id] = nil
	end

	function InputManager:BeginCapture(callback: (Enum.KeyCode) -> ())
		self:Init()
		self.CapturingCallback = callback
	end

	function InputManager:SetInputLock(locked: boolean)
		self.ActiveInputLock = not not locked
	end

	function InputManager:Destroy()
		table.clear(self.Bindings)
		self.CapturingCallback = nil
		self.ActiveInputLock = false
		for _, conn in ipairs(self.Connections) do
			pcall(function() conn:Disconnect() end)
		end
		table.clear(self.Connections)
	end

	return InputManager
end

-- ============================================================================
-- Configuration.lua
-- ============================================================================
Modules["Configuration"] = function()
	local Compatibility = requireModule("Compatibility")
	local Utilities = requireModule("Utilities")
	local Configuration = {}

	function Configuration.BuildPath(folderName: string?, fileName: string?): (string, string)
		local folder = tostring(folderName or "Hydrogen")
		local file = tostring(fileName or "Configuration")
		if not file:match("%.json$") then file = file .. ".json" end
		return folder, folder .. "/" .. file
	end

	function Configuration.Save(window, configName: string?): (boolean, string?)
		local cfg = window._configSaving or {}
		local folder, path = Configuration.BuildPath(cfg.FolderName, configName or cfg.FileName)
		if Compatibility.Capabilities.makefolder and not Compatibility.IsFolder(folder) then
			Compatibility.MakeFolder(folder)
		end

		local payload = { Version = 2, Theme = window._themeName, Locale = window._localization.Locale, Elements = {} }
		for id, element in pairs(window._elementsByFlag) do
			if element and not element._destroyed and element.Get then
				local ok, val = pcall(element.Get, element)
				if ok then payload.Elements[id] = Utilities.SanitizeForJSON(val) end
			end
		end

		local okEncode, encoded = Utilities.EncodeJSON(payload)
		if not okEncode then return false, encoded end
		if not Compatibility.HasFileAPI() then
			window._memoryConfigs[path] = encoded
			return true, "Saved in memory."
		end
		return Compatibility.WriteFile(path, encoded)
	end

	local function reviveValue(val: any)
		if type(val) == "table" then
			if val.__type == "Color3" then
				return Color3.fromRGB(tonumber(val.r) or 255, tonumber(val.g) or 255, tonumber(val.b) or 255)
			end
			if val.__type == "EnumItem" and val.enum == "KeyCode" then
				return Utilities.ParseKeyCode(val.name)
			end
		end
		return val
	end

	function Configuration.Load(window, configName: string?): (boolean, string?)
		local cfg = window._configSaving or {}
		local _, path = Configuration.BuildPath(cfg.FolderName, configName or cfg.FileName)
		local raw = nil
		if Compatibility.HasFileAPI() then
			if not Compatibility.IsFile(path) then return false, "File not found." end
			local okRead, content = Compatibility.ReadFile(path)
			if not okRead then return false, content end
			raw = content
		else
			raw = window._memoryConfigs[path]
			if not raw then return false, "Config not found." end
		end
		local okDecode, decoded = Utilities.DecodeJSON(raw)
		if not okDecode then return false, decoded end
		if type(decoded.Theme) == "string" then pcall(window.ChangeTheme, window, decoded.Theme) end
		if type(decoded.Locale) == "string" then pcall(window.SetLocale, window, decoded.Locale) end
		if type(decoded.Elements) == "table" then
			for flag, value in pairs(decoded.Elements) do
				local el = window._elementsByFlag[flag]
				if el and not el._destroyed and el.Set then
					pcall(el.Set, el, reviveValue(value))
				end
			end
		end
		return true, nil
	end

	function Configuration.List(window): { string }
		local cfg = window._configSaving or {}
		local folder = tostring(cfg.FolderName or "Hydrogen")
		local results = {}
		if Compatibility.Capabilities.listfiles then
			local ok, files = Compatibility.ListFiles(folder)
			if ok then
				for _, f in ipairs(files) do
					local name = f:match("([^/\\]+)%.json$") or f:match("([^/\\]+)$")
					if name then table.insert(results, name) end
				end
			end
		end
		for path in pairs(window._memoryConfigs) do
			local name = path:match("([^/\\]+)%.json$") or path
			if not table.find(results, name) then table.insert(results, name) end
		end
		return results
	end

	function Configuration.Delete(window, configName: string): (boolean, string?)
		local cfg = window._configSaving or {}
		local _, path = Configuration.BuildPath(cfg.FolderName, configName)
		window._memoryConfigs[path] = nil
		if Compatibility.Capabilities.delfile and Compatibility.IsFile(path) then
			return Compatibility.DeleteFile(path)
		end
		return true, nil
	end

	return Configuration
end

-- ============================================================================
-- Notifications.lua
-- ============================================================================
Modules["Notifications"] = function()
	local Utilities = requireModule("Utilities")
	local Animations = requireModule("Animations")
	local Notifications = {}
	Notifications.__index = Notifications

	local TYPE_COLORS = {
		Info = Color3.fromRGB(59, 130, 246),
		Success = Color3.fromRGB(16, 185, 129),
		Warning = Color3.fromRGB(245, 158, 11),
		Error = Color3.fromRGB(239, 68, 68),
	}

	function Notifications.new(parentGui: Instance, themeRefProvider: () -> table)
		local self = setmetatable({}, Notifications)
		self.GetTheme = themeRefProvider
		self.MaxActive = 4
		self.Queue = {}
		self.Active = {}

		local holder = Instance.new("Frame")
		holder.Name = "HydrogenNotifications"
		holder.AnchorPoint = Vector2.new(1, 1)
		holder.Position = UDim2.new(1, -16, 1, -16)
		holder.Size = UDim2.new(0, 310, 1, -32)
		holder.BackgroundTransparency = 1
		holder.ZIndex = 100
		holder.Parent = parentGui

		local layout = Instance.new("UIListLayout")
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.VerticalAlignment = Enum.VerticalAlignment.Bottom
		layout.Padding = UDim.new(0, 8)
		layout.Parent = holder

		self.Holder = holder
		return self
	end

	function Notifications:Notify(config: table)
		table.insert(self.Queue, config or {})
		self:_drain()
	end

	function Notifications:_drain()
		while #self.Active < self.MaxActive and #self.Queue > 0 do
			self:_spawn(table.remove(self.Queue, 1))
		end
	end

	function Notifications:_spawn(cfg: table)
		local theme = self.GetTheme()
		local accent = TYPE_COLORS[cfg.Type or "Info"] or theme.Accent
		local duration = tonumber(cfg.Duration) or 4

		local card = Instance.new("Frame")
		card.Size = UDim2.new(1, 0, 0, 74)
		card.Position = UDim2.new(1, 340, 0, 0)
		card.BackgroundColor3 = theme.SecondaryBackground
		card.BorderSizePixel = 0
		card.ClipsDescendants = true
		card.ZIndex = 101
		card.Parent = self.Holder
		Utilities.AddCorner(card, 10)
		Utilities.AddStroke(card, theme.Border, 1, 0.25)

		local titleLbl = Instance.new("TextLabel")
		titleLbl.Size = UDim2.new(1, -24, 0, 20)
		titleLbl.Position = UDim2.new(0, 14, 0, 10)
		titleLbl.BackgroundTransparency = 1
		titleLbl.Font = Enum.Font.GothamBold
		titleLbl.TextSize = 13
		titleLbl.TextXAlignment = Enum.TextXAlignment.Left
		titleLbl.TextColor3 = theme.Text
		titleLbl.Text = tostring(cfg.Title or "Hydrogen")
		titleLbl.ZIndex = 102
		titleLbl.Parent = card

		local bodyLbl = Instance.new("TextLabel")
		bodyLbl.Size = UDim2.new(1, -24, 0, 32)
		bodyLbl.Position = UDim2.new(0, 14, 0, 31)
		bodyLbl.BackgroundTransparency = 1
		bodyLbl.Font = Enum.Font.Gotham
		bodyLbl.TextSize = 12
		bodyLbl.TextWrapped = true
		bodyLbl.TextXAlignment = Enum.TextXAlignment.Left
		bodyLbl.TextYAlignment = Enum.TextYAlignment.Top
		bodyLbl.TextColor3 = theme.SecondaryText
		bodyLbl.Text = tostring(cfg.Content or "")
		bodyLbl.ZIndex = 102
		bodyLbl.Parent = card

		local progressBg = Instance.new("Frame")
		progressBg.AnchorPoint = Vector2.new(0, 1)
		progressBg.Position = UDim2.new(0, 0, 1, 0)
		progressBg.Size = UDim2.new(1, 0, 0, 3)
		progressBg.BackgroundColor3 = theme.Border
		progressBg.BorderSizePixel = 0
		progressBg.ZIndex = 102
		progressBg.Parent = card

		local progressFill = Instance.new("Frame")
		progressFill.Size = UDim2.new(1, 0, 1, 0)
		progressFill.BackgroundColor3 = accent
		progressFill.BorderSizePixel = 0
		progressFill.ZIndex = 103
		progressFill.Parent = progressBg

		table.insert(self.Active, card)
		Animations.Smooth(card, { Position = UDim2.new(0, 0, 0, 0) })
		Animations.Linear(progressFill, duration, { Size = UDim2.new(0, 0, 1, 0) })

		task.delay(duration, function()
			if not card.Parent then return end
			Animations.Fast(card, { Position = UDim2.new(1, 340, 0, 0) })
			task.wait(0.2)
			local idx = table.find(self.Active, card)
			if idx then table.remove(self.Active, idx) end
			pcall(function() card:Destroy() end)
			self:_drain()
		end)
	end

	function Notifications:Destroy()
		table.clear(self.Queue)
		for _, c in ipairs(self.Active) do pcall(function() c:Destroy() end) end
		table.clear(self.Active)
		if self.Holder then pcall(function() self.Holder:Destroy() end) end
	end

	return Notifications
end

-- ============================================================================
-- Elements.lua
-- ============================================================================
Modules["Elements"] = function()
	local UserInputService = game:GetService("UserInputService")
	local Utilities = requireModule("Utilities")
	local Animations = requireModule("Animations")
	local InputManager = requireModule("InputManager")

	local Elements = {}

	local function attachElementBase(element, container: Frame, tab, config: table)
		element._destroyed = false
		element._visible = true
		element._disabled = false
		element._description = tostring(config.Description or "")
		element._frame = container
		element._tab = tab
		element._window = tab._window
		element._flag = config.Flag or config.Name
		element._default = config.Default

		if element._flag then
			tab._window._elementsByFlag[tostring(element._flag)] = element
		end

		function element:Get() return self._value end
		function element:SetVisible(visible: boolean)
			if self._destroyed then return end
			self._visible = not not visible
			self._frame.Visible = self._visible
		end
		function element:SetDisabled(disabled: boolean)
			if self._destroyed then return end
			self._disabled = not not disabled
			self._frame.Active = not self._disabled
			if self._applyDisabled then self:_applyDisabled(self._disabled) end
		end
		function element:SetDescription(text: string)
			if self._destroyed then return end
			self._description = tostring(text or "")
			if self._descLabel then
				self._descLabel.Text = self._description
				self._descLabel.Visible = self._description ~= ""
			end
		end
		function element:Refresh()
			if self._destroyed then return end
			self:_applyTheme(self._window:GetTheme())
		end
		function element:MoveTo(index: number)
			if not self._destroyed then self._tab:_moveElementTo(self, index) end
		end
		function element:MoveToTop() self:MoveTo(1) end
		function element:MoveToBottom() self:MoveTo(#self._tab._elements) end
		function element:MoveUp()
			local idx = table.find(self._tab._elements, self)
			if idx and idx > 1 then self:MoveTo(idx - 1) end
		end
		function element:MoveDown()
			local idx = table.find(self._tab._elements, self)
			if idx and idx < #self._tab._elements then self:MoveTo(idx + 1) end
		end
		function element:Destroy()
			if self._destroyed then return end
			self._destroyed = true
			if self._cleanup then pcall(self._cleanup) end
			if self._flag and self._window._elementsByFlag[tostring(self._flag)] == self then
				self._window._elementsByFlag[tostring(self._flag)] = nil
			end
			self._tab:_removeElement(self)
			pcall(function() self._frame:Destroy() end)
		end

		table.insert(tab._window._themedElements, element)
		return element
	end

	local function createBaseCard(parent: Instance, height: number, theme: table, interactive: boolean?)
		local card = Instance.new("Frame")
		card.Size = UDim2.new(1, -6, 0, height)
		card.BackgroundColor3 = theme.SecondaryBackground
		card.BorderSizePixel = 0
		card.Parent = parent
		Utilities.AddCorner(card, 9)
		local stroke = Utilities.AddStroke(card, theme.Border, 1, 0.35)

		if interactive then
			card.MouseEnter:Connect(function()
				Animations.Fast(card, { BackgroundColor3 = theme.CardHover })
			end)
			card.MouseLeave:Connect(function()
				Animations.Fast(card, { BackgroundColor3 = theme.SecondaryBackground })
			end)
		end

		return card, stroke
	end

	function Elements.CreateSection(tab, name: string)
		local theme = tab._window:GetTheme()
		local frame = Instance.new("Frame")
		frame.Size = UDim2.new(1, -6, 0, 24)
		frame.BackgroundTransparency = 1
		frame.Parent = tab._container

		local label = Instance.new("TextLabel")
		label.Position = UDim2.new(0, 4, 0, 4)
		label.Size = UDim2.new(1, -8, 1, -4)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamBold
		label.TextSize = 11
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.TextColor3 = theme.Accent
		label.Text = string.upper(tostring(name or "Section"))
		label.Parent = frame

		local el = { _value = name }
		function el:_applyTheme(t) label.TextColor3 = t.Accent end
		return attachElementBase(el, frame, tab, { Name = name })
	end

	function Elements.CreateDivider(tab)
		local theme = tab._window:GetTheme()
		local frame = Instance.new("Frame")
		frame.Size = UDim2.new(1, -6, 0, 10)
		frame.BackgroundTransparency = 1
		frame.Parent = tab._container

		local line = Instance.new("Frame")
		line.Size = UDim2.new(1, 0, 0, 1)
		line.Position = UDim2.new(0, 0, 0.5, 0)
		line.BackgroundColor3 = theme.Border
		line.BorderSizePixel = 0
		line.Parent = frame

		local el = { _value = true }
		function el:_applyTheme(t) line.BackgroundColor3 = t.Border end
		return attachElementBase(el, frame, tab, { Name = "Divider" })
	end

	function Elements.CreateButton(tab, config: table)
		config = config or {}
		local theme = tab._window:GetTheme()
		local hasDesc = config.Description ~= nil and config.Description ~= ""
		local card, stroke = createBaseCard(tab._container, hasDesc and 56 or 42, theme, true)

		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(1, 0, 1, 0)
		btn.BackgroundTransparency = 1
		btn.Text = ""
		btn.Parent = card

		local title = Instance.new("TextLabel")
		title.Position = UDim2.new(0, 14, 0, hasDesc and 10 or 0)
		title.Size = UDim2.new(1, -54, 0, hasDesc and 18 or 42)
		title.BackgroundTransparency = 1
		title.Font = Enum.Font.GothamMedium
		title.TextSize = 13
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.TextColor3 = theme.Text
		title.Text = tostring(config.Name or "Button")
		title.Parent = card

		local desc = Instance.new("TextLabel")
		desc.Position = UDim2.new(0, 14, 0, 30)
		desc.Size = UDim2.new(1, -54, 0, 16)
		desc.BackgroundTransparency = 1
		desc.Font = Enum.Font.Gotham
		desc.TextSize = 11
		desc.TextXAlignment = Enum.TextXAlignment.Left
		desc.TextColor3 = theme.SecondaryText
		desc.Text = tostring(config.Description or "")
		desc.Visible = hasDesc
		desc.Parent = card

		local arrow = Instance.new("TextLabel")
		arrow.AnchorPoint = Vector2.new(1, 0.5)
		arrow.Position = UDim2.new(1, -14, 0.5, 0)
		arrow.Size = UDim2.new(0, 20, 0, 20)
		arrow.BackgroundTransparency = 1
		arrow.Font = Enum.Font.GothamBold
		arrow.TextSize = 14
		arrow.TextColor3 = theme.SecondaryText
		arrow.Text = "›"
		arrow.Parent = card

		local el = { _value = nil, _descLabel = desc }
		function el:Set(newValue)
			if self._destroyed then return end
			self._value = newValue
			if not self._disabled and type(config.Callback) == "function" then pcall(config.Callback, newValue) end
		end
		function el:_applyTheme(t)
			theme = t
			card.BackgroundColor3 = t.SecondaryBackground
			stroke.Color = t.Border
			title.TextColor3 = t.Text
			desc.TextColor3 = t.SecondaryText
			arrow.TextColor3 = t.SecondaryText
		end
		function el:_applyDisabled(disabled: boolean)
			title.TextTransparency = disabled and 0.5 or 0
		end

		btn.MouseButton1Click:Connect(function()
			if el._disabled then return end
			Animations.Fast(stroke, { Color = tab._window:GetTheme().Accent, Transparency = 0 })
			task.delay(0.16, function()
				if not el._destroyed then
					Animations.Fast(stroke, { Color = tab._window:GetTheme().Border, Transparency = 0.35 })
				end
			end)
			if type(config.Callback) == "function" then pcall(config.Callback) end
		end)

		return attachElementBase(el, card, tab, config)
	end

	function Elements.CreateToggle(tab, config: table)
		config = config or {}
		local theme = tab._window:GetTheme()
		local hasDesc = config.Description ~= nil and config.Description ~= ""
		local card, stroke = createBaseCard(tab._container, hasDesc and 56 or 44, theme, true)

		local title = Instance.new("TextLabel")
		title.Position = UDim2.new(0, 14, 0, hasDesc and 10 or 0)
		title.Size = UDim2.new(1, -78, 0, hasDesc and 18 or 44)
		title.BackgroundTransparency = 1
		title.Font = Enum.Font.GothamMedium
		title.TextSize = 13
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.TextColor3 = theme.Text
		title.Text = tostring(config.Name or "Toggle")
		title.Parent = card

		local desc = Instance.new("TextLabel")
		desc.Position = UDim2.new(0, 14, 0, 30)
		desc.Size = UDim2.new(1, -78, 0, 16)
		desc.BackgroundTransparency = 1
		desc.Font = Enum.Font.Gotham
		desc.TextSize = 11
		desc.TextXAlignment = Enum.TextXAlignment.Left
		desc.TextColor3 = theme.SecondaryText
		desc.Text = tostring(config.Description or "")
		desc.Visible = hasDesc
		desc.Parent = card

		local track = Instance.new("TextButton")
		track.AnchorPoint = Vector2.new(1, 0.5)
		track.Position = UDim2.new(1, -14, 0.5, 0)
		track.Size = UDim2.new(0, 44, 0, 24)
		track.Text = ""
		track.BorderSizePixel = 0
		track.Parent = card
		Utilities.AddCorner(track, 12)

		local knob = Instance.new("Frame")
		knob.AnchorPoint = Vector2.new(0, 0.5)
		knob.Position = UDim2.new(0, 3, 0.5, 0)
		knob.Size = UDim2.new(0, 18, 0, 18)
		knob.BackgroundColor3 = Color3.new(1, 1, 1)
		knob.BorderSizePixel = 0
		knob.Parent = track
		Utilities.AddCorner(knob, 9)

		local initial = config.CurrentValue
		if initial == nil then initial = config.Default end
		local el = { _value = not not initial, _descLabel = desc }

		local function syncVisual(state: boolean)
			local t = tab._window:GetTheme()
			Animations.Fast(track, { BackgroundColor3 = state and t.Accent or t.Border })
			Animations.Fast(knob, { Position = state and UDim2.new(0, 23, 0.5, 0) or UDim2.new(0, 3, 0.5, 0) })
		end

		function el:Set(newValue: boolean)
			if self._destroyed then return end
			self._value = not not newValue
			syncVisual(self._value)
			if type(config.Callback) == "function" then pcall(config.Callback, self._value) end
		end
		function el:_applyTheme(t)
			theme = t
			card.BackgroundColor3 = t.SecondaryBackground
			stroke.Color = t.Border
			title.TextColor3 = t.Text
			desc.TextColor3 = t.SecondaryText
			syncVisual(self._value)
		end

		track.MouseButton1Click:Connect(function()
			if not el._disabled then el:Set(not el._value) end
		end)

		syncVisual(el._value)
		return attachElementBase(el, card, tab, config)
	end

	function Elements.CreateSlider(tab, config: table)
		config = config or {}
		local theme = tab._window:GetTheme()
		local range = config.Range or { 0, 100 }
		local minVal = tonumber(range[1]) or 0
		local maxVal = tonumber(range[2]) or 100
		local increment = tonumber(config.Increment) or 1
		local suffix = tostring(config.Suffix or "")

		local card, stroke = createBaseCard(tab._container, 62, theme, false)

		local title = Instance.new("TextLabel")
		title.Position = UDim2.new(0, 14, 0, 10)
		title.Size = UDim2.new(0.65, 0, 0, 18)
		title.BackgroundTransparency = 1
		title.Font = Enum.Font.GothamMedium
		title.TextSize = 13
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.TextColor3 = theme.Text
		title.Text = tostring(config.Name or "Slider")
		title.Parent = card

		local numBox = Instance.new("TextBox")
		numBox.AnchorPoint = Vector2.new(1, 0)
		numBox.Position = UDim2.new(1, -14, 0, 8)
		numBox.Size = UDim2.new(0, 78, 0, 22)
		numBox.BackgroundColor3 = theme.Background
		numBox.Font = Enum.Font.Code
		numBox.TextSize = 11
		numBox.TextColor3 = theme.Text
		numBox.ClearTextOnFocus = false
		numBox.Parent = card
		Utilities.AddCorner(numBox, 5)

		local hitbox = Instance.new("Frame")
		hitbox.Position = UDim2.new(0, 14, 0, 34)
		hitbox.Size = UDim2.new(1, -28, 0, 20)
		hitbox.BackgroundTransparency = 1
		hitbox.Parent = card

		local barBg = Instance.new("Frame")
		barBg.AnchorPoint = Vector2.new(0, 0.5)
		barBg.Position = UDim2.new(0, 0, 0.5, 0)
		barBg.Size = UDim2.new(1, 0, 0, 6)
		barBg.BackgroundColor3 = theme.Border
		barBg.BorderSizePixel = 0
		barBg.Parent = hitbox
		Utilities.AddCorner(barBg, 3)

		local fill = Instance.new("Frame")
		fill.Size = UDim2.new(0, 0, 1, 0)
		fill.BackgroundColor3 = theme.Accent
		fill.BorderSizePixel = 0
		fill.Parent = barBg
		Utilities.AddCorner(fill, 3)

		local thumb = Instance.new("Frame")
		thumb.AnchorPoint = Vector2.new(0.5, 0.5)
		thumb.Position = UDim2.new(0, 0, 0.5, 0)
		thumb.Size = UDim2.new(0, 14, 0, 14)
		thumb.BackgroundColor3 = Color3.new(1, 1, 1)
		thumb.BorderSizePixel = 0
		thumb.Parent = barBg
		Utilities.AddCorner(thumb, 7)

		local defaultVal = Utilities.Clamp(tonumber(config.Default) or minVal, minVal, maxVal)
		local el = { _value = defaultVal }
		local dragging = false

		local function updateVisual(val: number)
			local alpha = (maxVal == minVal) and 0 or Utilities.Clamp((val - minVal) / (maxVal - minVal), 0, 1)
			Animations.Fast(fill, { Size = UDim2.new(alpha, 0, 1, 0) })
			Animations.Fast(thumb, { Position = UDim2.new(alpha, 0, 0.5, 0) })
			numBox.Text = tostring(val) .. suffix
		end

		function el:Set(newValue: number)
			if self._destroyed then return end
			local num = tonumber(newValue)
			if not num then return end
			num = Utilities.Clamp(Utilities.RoundToIncrement(num, increment), minVal, maxVal)
			self._value = num
			updateVisual(num)
			if type(config.Callback) == "function" then pcall(config.Callback, num) end
		end

		function el:_applyTheme(t)
			card.BackgroundColor3 = t.SecondaryBackground
			stroke.Color = t.Border
			title.TextColor3 = t.Text
			numBox.BackgroundColor3 = t.Background
			numBox.TextColor3 = t.Text
			barBg.BackgroundColor3 = t.Border
			fill.BackgroundColor3 = t.Accent
		end

		numBox.Focused:Connect(function() InputManager:SetInputLock(true) end)
		numBox.FocusLost:Connect(function()
			InputManager:SetInputLock(false)
			if el._disabled then return end
			local parsed = tonumber((numBox.Text:gsub("[^%d%.%-]", "")))
			if parsed then el:Set(parsed) else updateVisual(el._value) end
		end)

		local function applyFromX(x: number)
			local alpha = Utilities.Clamp((x - barBg.AbsolutePosition.X) / math.max(barBg.AbsoluteSize.X, 1), 0, 1)
			el:Set(minVal + alpha * (maxVal - minVal))
		end

		hitbox.InputBegan:Connect(function(input)
			if el._disabled then return end
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				dragging = true
				applyFromX(input.Position.X)
			end
		end)
		local c1 = UserInputService.InputChanged:Connect(function(input)
			if dragging and not el._disabled and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
				applyFromX(input.Position.X)
			end
		end)
		local c2 = UserInputService.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				dragging = false
			end
		end)
		el._cleanup = function() c1:Disconnect(); c2:Disconnect() end

		updateVisual(defaultVal)
		return attachElementBase(el, card, tab, config)
	end

	function Elements.CreateDropdown(tab, config: table)
		config = config or {}
		local theme = tab._window:GetTheme()
		local multi = not not config.MultipleOptions
		local options = table.clone(config.Options or {})
		local expanded = false

		local card, stroke = createBaseCard(tab._container, 46, theme, false)
		card.ClipsDescendants = true

		local headerBtn = Instance.new("TextButton")
		headerBtn.Size = UDim2.new(1, 0, 0, 46)
		headerBtn.BackgroundTransparency = 1
		headerBtn.Text = ""
		headerBtn.Parent = card

		local title = Instance.new("TextLabel")
		title.Position = UDim2.new(0, 14, 0, 0)
		title.Size = UDim2.new(0.45, 0, 1, 0)
		title.BackgroundTransparency = 1
		title.Font = Enum.Font.GothamMedium
		title.TextSize = 13
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.TextColor3 = theme.Text
		title.Text = tostring(config.Name or "Dropdown")
		title.Parent = headerBtn

		local valueLbl = Instance.new("TextLabel")
		valueLbl.Position = UDim2.new(0.45, 0, 0, 0)
		valueLbl.Size = UDim2.new(0.55, -28, 1, 0)
		valueLbl.BackgroundTransparency = 1
		valueLbl.Font = Enum.Font.Gotham
		valueLbl.TextSize = 12
		valueLbl.TextXAlignment = Enum.TextXAlignment.Right
		valueLbl.TextColor3 = theme.SecondaryText
		valueLbl.Parent = headerBtn

		local searchBox = Instance.new("TextBox")
		searchBox.Position = UDim2.new(0, 12, 0, 50)
		searchBox.Size = UDim2.new(1, -24, 0, 28)
		searchBox.BackgroundColor3 = theme.Background
		searchBox.Font = Enum.Font.Gotham
		searchBox.TextSize = 12
		searchBox.TextColor3 = theme.Text
		searchBox.PlaceholderText = "Search..."
		searchBox.Text = ""
		searchBox.Parent = card
		Utilities.AddCorner(searchBox, 6)

		local listFrame = Instance.new("ScrollingFrame")
		listFrame.Position = UDim2.new(0, 12, 0, 84)
		listFrame.Size = UDim2.new(1, -24, 0, 114)
		listFrame.BackgroundTransparency = 1
		listFrame.ScrollBarThickness = 3
		listFrame.Parent = card

		local listLayout = Instance.new("UIListLayout")
		listLayout.Padding = UDim.new(0, 4)
		listLayout.Parent = listFrame

		local el = { _value = multi and (type(config.Default) == "table" and table.clone(config.Default) or {}) or config.Default }

		local function refreshLabel()
			if multi then
				valueLbl.Text = #el._value > 0 and table.concat(el._value, ", ") or "None"
			else
				valueLbl.Text = tostring(el._value or "None")
			end
		end

		local function rebuildOptions(filter: string)
			for _, child in ipairs(listFrame:GetChildren()) do
				if child:IsA("TextButton") then child:Destroy() end
			end
			local q = string.lower(filter or "")
			local count = 0
			for _, opt in ipairs(options) do
				local s = tostring(opt)
				if q == "" or string.find(string.lower(s), q, 1, true) then
					count += 1
					local optBtn = Instance.new("TextButton")
					optBtn.Size = UDim2.new(1, -4, 0, 28)
					local selected = multi and (table.find(el._value, opt) ~= nil) or (el._value == opt)
					optBtn.BackgroundColor3 = selected and theme.Accent or theme.Background
					optBtn.Font = Enum.Font.Gotham
					optBtn.TextSize = 12
					optBtn.TextColor3 = selected and Color3.new(1, 1, 1) or theme.Text
					optBtn.Text = s
					optBtn.Parent = listFrame
					Utilities.AddCorner(optBtn, 6)
					optBtn.MouseButton1Click:Connect(function()
						if el._disabled then return end
						if multi then
							local nextList = table.clone(el._value)
							local idx = table.find(nextList, opt)
							if idx then table.remove(nextList, idx) else table.insert(nextList, opt) end
							el:Set(nextList)
						else
							el:Set(opt)
							expanded = false
							Animations.Fast(card, { Size = UDim2.new(1, -6, 0, 46) })
						end
					end)
				end
			end
			listFrame.CanvasSize = UDim2.new(0, 0, 0, count * 32)
		end

		function el:Set(newValue)
			if self._destroyed then return end
			self._value = multi and (type(newValue) == "table" and table.clone(newValue) or {}) or newValue
			refreshLabel()
			rebuildOptions(searchBox.Text)
			if type(config.Callback) == "function" then pcall(config.Callback, self._value) end
		end
		function el:SetOptions(newOptions: { any })
			options = table.clone(newOptions or {})
			rebuildOptions(searchBox.Text)
		end
		function el:_applyTheme(t)
			theme = t
			card.BackgroundColor3 = t.SecondaryBackground
			stroke.Color = t.Border
			title.TextColor3 = t.Text
			valueLbl.TextColor3 = t.SecondaryText
			searchBox.BackgroundColor3 = t.Background
			searchBox.TextColor3 = t.Text
			rebuildOptions(searchBox.Text)
		end

		headerBtn.MouseButton1Click:Connect(function()
			if el._disabled then return end
			expanded = not expanded
			Animations.Fast(card, { Size = UDim2.new(1, -6, 0, expanded and 210 or 46) })
		end)
		searchBox.Focused:Connect(function() InputManager:SetInputLock(true) end)
		searchBox.FocusLost:Connect(function() InputManager:SetInputLock(false) end)
		searchBox:GetPropertyChangedSignal("Text"):Connect(function() rebuildOptions(searchBox.Text) end)

		refreshLabel()
		rebuildOptions("")
		return attachElementBase(el, card, tab, config)
	end

	function Elements.CreateInput(tab, config: table)
		config = config or {}
		local theme = tab._window:GetTheme()
		local card, stroke = createBaseCard(tab._container, 48, theme, false)

		local title = Instance.new("TextLabel")
		title.Position = UDim2.new(0, 14, 0, 0)
		title.Size = UDim2.new(0.45, 0, 1, 0)
		title.BackgroundTransparency = 1
		title.Font = Enum.Font.GothamMedium
		title.TextSize = 13
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.TextColor3 = theme.Text
		title.Text = tostring(config.Name or "Input")
		title.Parent = card

		local box = Instance.new("TextBox")
		box.AnchorPoint = Vector2.new(1, 0.5)
		box.Position = UDim2.new(1, -14, 0.5, 0)
		box.Size = UDim2.new(0.5, -18, 0, 30)
		box.BackgroundColor3 = theme.Background
		box.Font = Enum.Font.Gotham
		box.TextSize = 12
		box.TextColor3 = theme.Text
		box.PlaceholderText = tostring(config.PlaceholderText or "")
		box.Text = tostring(config.Default or "")
		box.ClearTextOnFocus = false
		box.Parent = card
		Utilities.AddCorner(box, 6)

		local el = { _value = box.Text }
		local function validateAndCommit(text: string, finished: boolean)
			if config.Numeric then
				local num = tonumber(text)
				if not num then box.Text = tostring(el._value) return end
				text = tostring(num)
			end
			el._value = text
			box.Text = text
			if type(config.Callback) == "function" and (not config.Finished or finished) then
				pcall(config.Callback, text)
			end
		end

		function el:Set(newValue: string)
			if not self._destroyed then validateAndCommit(tostring(newValue or ""), true) end
		end
		function el:_applyTheme(t)
			card.BackgroundColor3 = t.SecondaryBackground
			stroke.Color = t.Border
			title.TextColor3 = t.Text
			box.BackgroundColor3 = t.Background
			box.TextColor3 = t.Text
		end

		box.Focused:Connect(function() InputManager:SetInputLock(true) end)
		box.FocusLost:Connect(function(enterPressed)
			InputManager:SetInputLock(false)
			if not el._disabled then validateAndCommit(box.Text, enterPressed or config.Finished) end
		end)

		return attachElementBase(el, card, tab, config)
	end

	function Elements.CreateKeybind(tab, config: table)
		config = config or {}
		local theme = tab._window:GetTheme()
		local card, stroke = createBaseCard(tab._container, 46, theme, true)

		local title = Instance.new("TextLabel")
		title.Position = UDim2.new(0, 14, 0, 0)
		title.Size = UDim2.new(0.6, 0, 1, 0)
		title.BackgroundTransparency = 1
		title.Font = Enum.Font.GothamMedium
		title.TextSize = 13
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.TextColor3 = theme.Text
		title.Text = tostring(config.Name or "Keybind")
		title.Parent = card

		local keyBtn = Instance.new("TextButton")
		keyBtn.AnchorPoint = Vector2.new(1, 0.5)
		keyBtn.Position = UDim2.new(1, -14, 0.5, 0)
		keyBtn.Size = UDim2.new(0, 108, 0, 26)
		keyBtn.BackgroundColor3 = theme.Background
		keyBtn.Font = Enum.Font.Code
		keyBtn.TextSize = 11
		keyBtn.TextColor3 = theme.Accent
		keyBtn.Parent = card
		Utilities.AddCorner(keyBtn, 6)

		local initialKey = Utilities.ParseKeyCode(config.Default) or Enum.KeyCode.F
		local bindId = ("kb_%s_%d"):format(tostring(config.Name or "Keybind"), os.clock() * 100000)
		local el = { _value = initialKey }

		InputManager:RegisterKeybind(bindId, initialKey, config.Mode or "Toggle", function(state: boolean)
			if not el._disabled and type(config.Callback) == "function" then
				pcall(config.Callback, state, el._value)
			end
		end)
		keyBtn.Text = initialKey.Name

		function el:Set(newKey)
			if self._destroyed then return end
			local parsed = Utilities.ParseKeyCode(newKey)
			if not parsed then return end
			self._value = parsed
			keyBtn.Text = parsed.Name
			InputManager:Rebind(bindId, parsed)
		end
		function el:_applyTheme(t)
			card.BackgroundColor3 = t.SecondaryBackground
			stroke.Color = t.Border
			title.TextColor3 = t.Text
			keyBtn.BackgroundColor3 = t.Background
			keyBtn.TextColor3 = t.Accent
		end

		keyBtn.MouseButton1Click:Connect(function()
			if el._disabled then return end
			keyBtn.Text = tab._window._localization:Translate("Press key...")
			InputManager:BeginCapture(function(captured)
				if not el._destroyed then el:Set(captured) end
			end)
		end)

		el._cleanup = function() InputManager:Unregister(bindId) end
		return attachElementBase(el, card, tab, config)
	end

	function Elements.CreateColorPicker(tab, config: table)
		config = config or {}
		local theme = tab._window:GetTheme()
		local card, stroke = createBaseCard(tab._container, 178, theme, false)

		local initialColor = typeof(config.Default) == "Color3" and config.Default or theme.Accent
		local h, s, v = Color3.toHSV(initialColor)

		local title = Instance.new("TextLabel")
		title.Position = UDim2.new(0, 14, 0, 10)
		title.Size = UDim2.new(0.6, 0, 0, 20)
		title.BackgroundTransparency = 1
		title.Font = Enum.Font.GothamMedium
		title.TextSize = 13
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.TextColor3 = theme.Text
		title.Text = tostring(config.Name or "Color Picker")
		title.Parent = card

		local preview = Instance.new("Frame")
		preview.AnchorPoint = Vector2.new(1, 0)
		preview.Position = UDim2.new(1, -14, 0, 10)
		preview.Size = UDim2.new(0, 48, 0, 22)
		preview.BackgroundColor3 = initialColor
		preview.BorderSizePixel = 0
		preview.Parent = card
		Utilities.AddCorner(preview, 6)

		local svBox = Instance.new("Frame")
		svBox.Position = UDim2.new(0, 14, 0, 38)
		svBox.Size = UDim2.new(1, -56, 0, 96)
		svBox.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
		svBox.BorderSizePixel = 0
		svBox.ClipsDescendants = true
		svBox.Parent = card
		Utilities.AddCorner(svBox, 6)

		local satGradFrame = Instance.new("Frame")
		satGradFrame.Size = UDim2.new(1, 0, 1, 0)
		satGradFrame.BackgroundColor3 = Color3.new(1, 1, 1)
		satGradFrame.BorderSizePixel = 0
		satGradFrame.Parent = svBox
		local satGrad = Instance.new("UIGradient")
		satGrad.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
		satGrad.Parent = satGradFrame

		local valGradFrame = Instance.new("Frame")
		valGradFrame.Size = UDim2.new(1, 0, 1, 0)
		valGradFrame.BackgroundColor3 = Color3.new(0, 0, 0)
		valGradFrame.BorderSizePixel = 0
		valGradFrame.Parent = svBox
		local valGrad = Instance.new("UIGradient")
		valGrad.Rotation = 90
		valGrad.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0) })
		valGrad.Parent = valGradFrame

		local svCursor = Instance.new("Frame")
		svCursor.AnchorPoint = Vector2.new(0.5, 0.5)
		svCursor.Size = UDim2.new(0, 12, 0, 12)
		svCursor.BackgroundTransparency = 1
		svCursor.Parent = svBox
		Utilities.AddCorner(svCursor, 6)
		Utilities.AddStroke(svCursor, Color3.new(1, 1, 1), 2, 0)

		local hueBar = Instance.new("Frame")
		hueBar.AnchorPoint = Vector2.new(1, 0)
		hueBar.Position = UDim2.new(1, -14, 0, 38)
		hueBar.Size = UDim2.new(0, 22, 0, 96)
		hueBar.BackgroundColor3 = Color3.new(1, 1, 1)
		hueBar.BorderSizePixel = 0
		hueBar.Parent = card
		Utilities.AddCorner(hueBar, 6)
		local hueGrad = Instance.new("UIGradient")
		hueGrad.Rotation = 90
		hueGrad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 0, 0)),
			ColorSequenceKeypoint.new(0.16, Color3.fromRGB(255, 255, 0)),
			ColorSequenceKeypoint.new(0.33, Color3.fromRGB(0, 255, 0)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(0, 255, 255)),
			ColorSequenceKeypoint.new(0.66, Color3.fromRGB(0, 0, 255)),
			ColorSequenceKeypoint.new(0.83, Color3.fromRGB(255, 0, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 0, 0)),
		})
		hueGrad.Parent = hueBar

		local hueCursor = Instance.new("Frame")
		hueCursor.AnchorPoint = Vector2.new(0.5, 0.5)
		hueCursor.Position = UDim2.new(0.5, 0, h, 0)
		hueCursor.Size = UDim2.new(1, 4, 0, 4)
		hueCursor.BackgroundColor3 = Color3.new(1, 1, 1)
		hueCursor.BorderSizePixel = 0
		hueCursor.Parent = hueBar

		local hexBox = Instance.new("TextBox")
		hexBox.Position = UDim2.new(0, 14, 0, 142)
		hexBox.Size = UDim2.new(0, 110, 0, 26)
		hexBox.BackgroundColor3 = theme.Background
		hexBox.Font = Enum.Font.Code
		hexBox.TextSize = 11
		hexBox.TextColor3 = theme.Text
		hexBox.Parent = card
		Utilities.AddCorner(hexBox, 5)

		local rgbBox = Instance.new("TextBox")
		rgbBox.Position = UDim2.new(0, 132, 0, 142)
		rgbBox.Size = UDim2.new(1, -146, 0, 26)
		rgbBox.BackgroundColor3 = theme.Background
		rgbBox.Font = Enum.Font.Code
		rgbBox.TextSize = 11
		rgbBox.TextColor3 = theme.Text
		rgbBox.Parent = card
		Utilities.AddCorner(rgbBox, 5)

		local el = { _value = initialColor }
		local draggingSV, draggingHue = false, false

		local function syncColor(fireCallback: boolean?)
			local c = Color3.fromHSV(h, s, v)
			el._value = c
			svBox.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
			svCursor.Position = UDim2.new(s, 0, 1 - v, 0)
			hueCursor.Position = UDim2.new(0.5, 0, h, 0)
			preview.BackgroundColor3 = c
			hexBox.Text = Utilities.Color3ToHex(c)
			rgbBox.Text = ("%d, %d, %d"):format(math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255))
			if fireCallback and type(config.Callback) == "function" then pcall(config.Callback, c) end
		end

		function el:Set(newColor: Color3)
			if self._destroyed or typeof(newColor) ~= "Color3" then return end
			h, s, v = Color3.toHSV(newColor)
			syncColor(true)
		end
		function el:_applyTheme(t)
			card.BackgroundColor3 = t.SecondaryBackground
			stroke.Color = t.Border
			title.TextColor3 = t.Text
			hexBox.BackgroundColor3 = t.Background
			hexBox.TextColor3 = t.Text
			rgbBox.BackgroundColor3 = t.Background
			rgbBox.TextColor3 = t.Text
		end

		svBox.InputBegan:Connect(function(input)
			if not el._disabled and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
				draggingSV = true
				s = Utilities.Clamp((input.Position.X - svBox.AbsolutePosition.X) / math.max(svBox.AbsoluteSize.X, 1), 0, 1)
				v = 1 - Utilities.Clamp((input.Position.Y - svBox.AbsolutePosition.Y) / math.max(svBox.AbsoluteSize.Y, 1), 0, 1)
				syncColor(false)
			end
		end)
		hueBar.InputBegan:Connect(function(input)
			if not el._disabled and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
				draggingHue = true
				h = Utilities.Clamp((input.Position.Y - hueBar.AbsolutePosition.Y) / math.max(hueBar.AbsoluteSize.Y, 1), 0, 1)
				syncColor(false)
			end
		end)
		local c1 = UserInputService.InputChanged:Connect(function(input)
			if el._disabled then return end
			if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
				if draggingSV then
					s = Utilities.Clamp((input.Position.X - svBox.AbsolutePosition.X) / math.max(svBox.AbsoluteSize.X, 1), 0, 1)
					v = 1 - Utilities.Clamp((input.Position.Y - svBox.AbsolutePosition.Y) / math.max(svBox.AbsoluteSize.Y, 1), 0, 1)
					syncColor(false)
				elseif draggingHue then
					h = Utilities.Clamp((input.Position.Y - hueBar.AbsolutePosition.Y) / math.max(hueBar.AbsoluteSize.Y, 1), 0, 1)
					syncColor(false)
				end
			end
		end)
		local c2 = UserInputService.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				if draggingSV or draggingHue then
					draggingSV = false
					draggingHue = false
					syncColor(true)
				end
			end
		end)
		hexBox.Focused:Connect(function() InputManager:SetInputLock(true) end)
		hexBox.FocusLost:Connect(function()
			InputManager:SetInputLock(false)
			local parsed = Utilities.HexToColor3(hexBox.Text)
			if parsed then el:Set(parsed) else syncColor(false) end
		end)
		rgbBox.Focused:Connect(function() InputManager:SetInputLock(true) end)
		rgbBox.FocusLost:Connect(function()
			InputManager:SetInputLock(false)
			local r, g, b = rgbBox.Text:match("(%d+)%s*,%s*(%d+)%s*,%s*(%d+)")
			if r and g and b then
				el:Set(Color3.fromRGB(Utilities.Clamp(tonumber(r), 0, 255), Utilities.Clamp(tonumber(g), 0, 255), Utilities.Clamp(tonumber(b), 0, 255)))
			else
				syncColor(false)
			end
		end)
		el._cleanup = function() c1:Disconnect(); c2:Disconnect() end

		syncColor(false)
		return attachElementBase(el, card, tab, config)
	end

	function Elements.CreateLabel(tab, text: string, icon: string?, color: Color3?, ignoreTheme: boolean?)
		local theme = tab._window:GetTheme()
		local card, stroke = createBaseCard(tab._container, 36, theme, false)
		local lbl = Instance.new("TextLabel")
		lbl.Position = UDim2.new(0, 14, 0, 0)
		lbl.Size = UDim2.new(1, -28, 1, 0)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.Gotham
		lbl.TextSize = 12
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextColor3 = color or theme.Text
		lbl.Text = tostring(text or "")
		lbl.Parent = card

		local el = { _value = text }
		function el:Set(newText: string)
			if not self._destroyed then self._value = tostring(newText or ""); lbl.Text = self._value end
		end
		function el:_applyTheme(t)
			card.BackgroundColor3 = t.SecondaryBackground
			stroke.Color = t.Border
			if not ignoreTheme and not color then lbl.TextColor3 = t.Text end
		end
		return attachElementBase(el, card, tab, { Name = text })
	end

	function Elements.CreateParagraph(tab, config: table)
		config = config or {}
		local theme = tab._window:GetTheme()
		local card, stroke = createBaseCard(tab._container, 80, theme, false)

		local title = Instance.new("TextLabel")
		title.Position = UDim2.new(0, 14, 0, 10)
		title.Size = UDim2.new(1, -28, 0, 18)
		title.BackgroundTransparency = 1
		title.Font = Enum.Font.GothamBold
		title.TextSize = 13
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.TextColor3 = theme.Text
		title.Text = tostring(config.Title or "Paragraph")
		title.Parent = card

		local content = Instance.new("TextLabel")
		content.Position = UDim2.new(0, 14, 0, 32)
		content.Size = UDim2.new(1, -28, 1, -40)
		content.BackgroundTransparency = 1
		content.Font = Enum.Font.Gotham
		content.TextSize = 12
		content.TextWrapped = true
		content.TextXAlignment = Enum.TextXAlignment.Left
		content.TextYAlignment = Enum.TextYAlignment.Top
		content.TextColor3 = theme.SecondaryText
		content.Text = tostring(config.Content or "")
		content.Parent = card

		local el = { _value = config.Content or "" }
		function el:Set(newContent: string)
			if not self._destroyed then self._value = tostring(newContent or ""); content.Text = self._value end
		end
		function el:_applyTheme(t)
			card.BackgroundColor3 = t.SecondaryBackground
			stroke.Color = t.Border
			title.TextColor3 = t.Text
			content.TextColor3 = t.SecondaryText
		end
		return attachElementBase(el, card, tab, { Name = config.Title or "Paragraph" })
	end

	function Elements.CreateStat(tab, config: table)
		config = config or {}
		local theme = tab._window:GetTheme()
		local card, stroke = createBaseCard(tab._container, 64, theme, false)

		local title = Instance.new("TextLabel")
		title.Position = UDim2.new(0, 14, 0, 10)
		title.Size = UDim2.new(0.6, 0, 0, 18)
		title.BackgroundTransparency = 1
		title.Font = Enum.Font.GothamMedium
		title.TextSize = 12
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.TextColor3 = theme.SecondaryText
		title.Text = tostring(config.Title or "Stat")
		title.Parent = card

		local valLbl = Instance.new("TextLabel")
		valLbl.AnchorPoint = Vector2.new(1, 0)
		valLbl.Position = UDim2.new(1, -14, 0, 10)
		valLbl.Size = UDim2.new(0.35, 0, 0, 22)
		valLbl.BackgroundTransparency = 1
		valLbl.Font = Enum.Font.GothamBold
		valLbl.TextSize = 16
		valLbl.TextXAlignment = Enum.TextXAlignment.Right
		valLbl.TextColor3 = theme.Accent
		valLbl.Text = tostring(config.Value or "0")
		valLbl.Parent = card

		local desc = Instance.new("TextLabel")
		desc.Position = UDim2.new(0, 14, 0, 34)
		desc.Size = UDim2.new(1, -28, 0, 18)
		desc.BackgroundTransparency = 1
		desc.Font = Enum.Font.Gotham
		desc.TextSize = 11
		desc.TextXAlignment = Enum.TextXAlignment.Left
		desc.TextColor3 = theme.SecondaryText
		desc.Text = tostring(config.Description or "")
		desc.Parent = card

		local el = { _value = config.Value, _descLabel = desc }
		function el:Set(newValue)
			if not self._destroyed then self._value = newValue; valLbl.Text = tostring(newValue) end
		end
		function el:_applyTheme(t)
			card.BackgroundColor3 = t.SecondaryBackground
			stroke.Color = t.Border
			title.TextColor3 = t.SecondaryText
			valLbl.TextColor3 = t.Accent
			desc.TextColor3 = t.SecondaryText
		end
		return attachElementBase(el, card, tab, { Name = config.Title or "Stat", Description = config.Description })
	end

	function Elements.CreateProgress(tab, config: table)
		config = config or {}
		local theme = tab._window:GetTheme()
		local maximum = tonumber(config.Maximum) or 100
		local card, stroke = createBaseCard(tab._container, 54, theme, false)

		local title = Instance.new("TextLabel")
		title.Position = UDim2.new(0, 14, 0, 10)
		title.Size = UDim2.new(0.7, 0, 0, 18)
		title.BackgroundTransparency = 1
		title.Font = Enum.Font.GothamMedium
		title.TextSize = 13
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.TextColor3 = theme.Text
		title.Text = tostring(config.Name or "Progress")
		title.Parent = card

		local pctLbl = Instance.new("TextLabel")
		pctLbl.AnchorPoint = Vector2.new(1, 0)
		pctLbl.Position = UDim2.new(1, -14, 0, 10)
		pctLbl.Size = UDim2.new(0.25, 0, 0, 18)
		pctLbl.BackgroundTransparency = 1
		pctLbl.Font = Enum.Font.GothamBold
		pctLbl.TextSize = 12
		pctLbl.TextXAlignment = Enum.TextXAlignment.Right
		pctLbl.TextColor3 = theme.SecondaryText
		pctLbl.Parent = card

		local track = Instance.new("Frame")
		track.Position = UDim2.new(0, 14, 0, 34)
		track.Size = UDim2.new(1, -28, 0, 8)
		track.BackgroundColor3 = theme.Border
		track.BorderSizePixel = 0
		track.Parent = card
		Utilities.AddCorner(track, 4)

		local fill = Instance.new("Frame")
		fill.Size = UDim2.new(0, 0, 1, 0)
		fill.BackgroundColor3 = config.Color or theme.Accent
		fill.BorderSizePixel = 0
		fill.Parent = track
		Utilities.AddCorner(fill, 4)

		local el = { _value = Utilities.Clamp(tonumber(config.Value) or 0, 0, maximum) }
		local function sync(val: number)
			local alpha = maximum == 0 and 0 or Utilities.Clamp(val / maximum, 0, 1)
			Animations.Smooth(fill, { Size = UDim2.new(alpha, 0, 1, 0) })
			pctLbl.Text = ("%d%%"):format(math.round(alpha * 100))
		end
		function el:Set(newValue: number)
			if self._destroyed then return end
			self._value = Utilities.Clamp(tonumber(newValue) or 0, 0, maximum)
			sync(self._value)
		end
		function el:_applyTheme(t)
			card.BackgroundColor3 = t.SecondaryBackground
			stroke.Color = t.Border
			title.TextColor3 = t.Text
			pctLbl.TextColor3 = t.SecondaryText
			track.BackgroundColor3 = t.Border
			if not config.Color then fill.BackgroundColor3 = t.Accent end
		end
		sync(el._value)
		return attachElementBase(el, card, tab, config)
	end

	function Elements.CreateConsole(tab, config: table)
		config = config or {}
		local theme = tab._window:GetTheme()
		local limit = tonumber(config.Limit) or 100
		local card, stroke = createBaseCard(tab._container, 174, theme, false)

		local title = Instance.new("TextLabel")
		title.Position = UDim2.new(0, 14, 0, 8)
		title.Size = UDim2.new(0.65, 0, 0, 24)
		title.BackgroundTransparency = 1
		title.Font = Enum.Font.GothamBold
		title.TextSize = 12
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.TextColor3 = theme.Text
		title.Text = tostring(config.Name or "Console")
		title.Parent = card

		local clearBtn = Instance.new("TextButton")
		clearBtn.AnchorPoint = Vector2.new(1, 0)
		clearBtn.Position = UDim2.new(1, -12, 0, 8)
		clearBtn.Size = UDim2.new(0, 62, 0, 22)
		clearBtn.BackgroundColor3 = theme.Background
		clearBtn.Font = Enum.Font.GothamMedium
		clearBtn.TextSize = 11
		clearBtn.TextColor3 = theme.SecondaryText
		clearBtn.Text = tab._window._localization:Translate("Clear")
		clearBtn.Parent = card
		Utilities.AddCorner(clearBtn, 5)

		local scroll = Instance.new("ScrollingFrame")
		scroll.Position = UDim2.new(0, 12, 0, 38)
		scroll.Size = UDim2.new(1, -24, 1, -48)
		scroll.BackgroundColor3 = theme.Background
		scroll.BorderSizePixel = 0
		scroll.ScrollBarThickness = 3
		scroll.Parent = card
		Utilities.AddCorner(scroll, 6)

		local layout = Instance.new("UIListLayout")
		layout.Padding = UDim.new(0, 2)
		layout.Parent = scroll

		local LEVEL_COLORS = {
			Info = Color3.fromRGB(147, 197, 253),
			Success = Color3.fromRGB(110, 231, 183),
			Warning = Color3.fromRGB(252, 211, 77),
			Error = Color3.fromRGB(252, 165, 165),
		}

		local el = { _value = {} }
		local function rebuild()
			for _, child in ipairs(scroll:GetChildren()) do
				if child:IsA("TextLabel") then child:Destroy() end
			end
			for i, entry in ipairs(el._value) do
				local row = Instance.new("TextLabel")
				row.Size = UDim2.new(1, -8, 0, 18)
				row.BackgroundTransparency = 1
				row.Font = Enum.Font.Code
				row.TextSize = 11
				row.TextXAlignment = Enum.TextXAlignment.Left
				row.TextColor3 = LEVEL_COLORS[entry.Level] or theme.Text
				row.Text = ("  [%s] [%s] %s"):format(entry.Timestamp, entry.Level, entry.Message)
				row.LayoutOrder = i
				row.Parent = scroll
			end
			local totalH = #el._value * 20
			scroll.CanvasSize = UDim2.new(0, 0, 0, totalH)
			scroll.CanvasPosition = Vector2.new(0, math.max(0, totalH - scroll.AbsoluteSize.Y))
		end

		function el:AddMessage(message: string, level: string?)
			if self._destroyed then return end
			table.insert(self._value, { Timestamp = os.date("%H:%M:%S"), Level = level or "Info", Message = tostring(message or "") })
			while #self._value > limit do table.remove(self._value, 1) end
			rebuild()
		end
		function el:Clear()
			if self._destroyed then return end
			table.clear(self._value)
			rebuild()
		end
		function el:Set(messages: { table })
			if not self._destroyed and type(messages) == "table" then self._value = table.clone(messages); rebuild() end
		end
		function el:_applyTheme(t)
			theme = t
			card.BackgroundColor3 = t.SecondaryBackground
			stroke.Color = t.Border
			title.TextColor3 = t.Text
			clearBtn.BackgroundColor3 = t.Background
			clearBtn.TextColor3 = t.SecondaryText
			scroll.BackgroundColor3 = t.Background
			rebuild()
		end

		clearBtn.MouseButton1Click:Connect(function() el:Clear() end)
		return attachElementBase(el, card, tab, config)
	end

	return Elements
end

-- ============================================================================
-- Tabs.lua
-- ============================================================================
Modules["Tabs"] = function()
	local Utilities = requireModule("Utilities")
	local Animations = requireModule("Animations")
	local Elements = requireModule("Elements")
	local Tab = {}
	Tab.__index = Tab

	function Tab.new(window, name: string, icon: string?)
		local self = setmetatable({}, Tab)
		self._window = window
		self._name = tostring(name or "Tab")
		self._elements = {}
		local theme = window:GetTheme()

		local navBtn = Instance.new("TextButton")
		navBtn.Name = "Tab_" .. self._name
		navBtn.Size = UDim2.new(1, -6, 0, 36)
		navBtn.BackgroundColor3 = theme.CardHover
		navBtn.BackgroundTransparency = 1
		navBtn.Font = Enum.Font.GothamMedium
		navBtn.TextSize = 12
		navBtn.TextXAlignment = Enum.TextXAlignment.Left
		navBtn.TextColor3 = theme.SecondaryText
		navBtn.Text = "    " .. self._name
		navBtn.Parent = window._sidebarList
		Utilities.AddCorner(navBtn, 7)

		local indicator = Instance.new("Frame")
		indicator.AnchorPoint = Vector2.new(0, 0.5)
		indicator.Position = UDim2.new(0, 3, 0.5, 0)
		indicator.Size = UDim2.new(0, 3, 0, 0)
		indicator.BackgroundColor3 = theme.Accent
		indicator.BorderSizePixel = 0
		indicator.Parent = navBtn
		Utilities.AddCorner(indicator, 2)

		local container = Instance.new("ScrollingFrame")
		container.Name = "Content_" .. self._name
		container.Size = UDim2.new(1, 0, 1, 0)
		container.BackgroundTransparency = 1
		container.ScrollBarThickness = 3
		container.Visible = false
		container.Parent = window._contentHolder

		local layout = Instance.new("UIListLayout")
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Padding = UDim.new(0, 8)
		layout.Parent = container
		Utilities.AddPadding(container, 10, 14, 10, 10)

		layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
			container.CanvasSize = UDim2.new(0, 0, 0, layout.AbsoluteContentSize.Y + 28)
		end)

		self._navBtn = navBtn
		self._indicator = indicator
		self._container = container

		navBtn.MouseButton1Click:Connect(function()
			window:_selectTab(self)
		end)

		return self
	end

	function Tab:_setActive(active: boolean)
		local theme = self._window:GetTheme()
		self._container.Visible = active
		self._indicator.BackgroundColor3 = theme.Accent
		Animations.Fast(self._navBtn, {
			BackgroundTransparency = active and 0.15 or 1,
			BackgroundColor3 = active and theme.CardHover or theme.SecondaryBackground,
			TextColor3 = active and theme.Text or theme.SecondaryText,
		})
		Animations.Fast(self._indicator, {
			Size = active and UDim2.new(0, 3, 0, 18) or UDim2.new(0, 3, 0, 0),
		})
	end

	function Tab:_syncLayoutOrders()
		for idx, el in ipairs(self._elements) do
			if el._frame then el._frame.LayoutOrder = idx end
		end
	end
	function Tab:_moveElementTo(element, targetIndex: number)
		local currentIdx = table.find(self._elements, element)
		if not currentIdx then return end
		table.remove(self._elements, currentIdx)
		table.insert(self._elements, Utilities.Clamp(targetIndex, 1, #self._elements + 1), element)
		self:_syncLayoutOrders()
	end
	function Tab:_removeElement(element)
		local idx = table.find(self._elements, element)
		if idx then table.remove(self._elements, idx); self:_syncLayoutOrders() end
	end

	local function register(tab, el)
		table.insert(tab._elements, el)
		tab:_syncLayoutOrders()
		return el
	end

	function Tab:CreateSection(name: string) return register(self, Elements.CreateSection(self, name)) end
	function Tab:CreateDivider() return register(self, Elements.CreateDivider(self)) end
	function Tab:CreateButton(cfg: table) return register(self, Elements.CreateButton(self, cfg)) end
	function Tab:CreateToggle(cfg: table) return register(self, Elements.CreateToggle(self, cfg)) end
	function Tab:CreateSlider(cfg: table) return register(self, Elements.CreateSlider(self, cfg)) end
	function Tab:CreateDropdown(cfg: table) return register(self, Elements.CreateDropdown(self, cfg)) end
	function Tab:CreateInput(cfg: table) return register(self, Elements.CreateInput(self, cfg)) end
	function Tab:CreateKeybind(cfg: table) return register(self, Elements.CreateKeybind(self, cfg)) end
	function Tab:CreateColorPicker(cfg: table) return register(self, Elements.CreateColorPicker(self, cfg)) end
	function Tab:CreateLabel(text: string, icon: string?, color: Color3?, ignoreTheme: boolean?) return register(self, Elements.CreateLabel(self, text, icon, color, ignoreTheme)) end
	function Tab:CreateParagraph(cfg: table) return register(self, Elements.CreateParagraph(self, cfg)) end
	function Tab:CreateStat(cfg: table) return register(self, Elements.CreateStat(self, cfg)) end
	function Tab:CreateProgress(cfg: table) return register(self, Elements.CreateProgress(self, cfg)) end
	function Tab:CreateConsole(cfg: table) return register(self, Elements.CreateConsole(self, cfg)) end

	return Tab
end

-- ============================================================================
-- Window.lua
-- ============================================================================
Modules["Window"] = function()
	local Compatibility = requireModule("Compatibility")
	local Utilities = requireModule("Utilities")
	local Themes = requireModule("Themes")
	local Animations = requireModule("Animations")
	local Localization = requireModule("Localization")
	local Configuration = requireModule("Configuration")
	local Notifications = requireModule("Notifications")
	local InputManager = requireModule("InputManager")
	local Tab = requireModule("Tabs")

	local Window = {}
	Window.__index = Window

	local function resolveViewportSize()
		local cam = workspace.CurrentCamera
		local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
		local x = vp.X > 0 and vp.X or 1280
		local y = vp.Y > 0 and vp.Y or 720
		return x, y
	end

	local function clampPos(x: number, y: number, w: number, h: number, anchorX: number, anchorY: number)
		local vpX, vpY = resolveViewportSize()
		local minX = w * anchorX
		local maxX = math.max(minX, vpX - w * (1 - anchorX))
		local minY = h * anchorY
		local maxY = math.max(minY, vpY - h * (1 - anchorY))
		return math.clamp(x, minX, maxX), math.clamp(y, minY, maxY)
	end

	function Window.new(core, config: table)
		config = config or {}
		local self = setmetatable({}, Window)
		self._core = core
		self._destroyed = false
		self._visible = true
		self._tabs = {}
		self._activeTab = nil
		self._elementsByFlag = {}
		self._themedElements = {}
		self._memoryConfigs = {}
		self._localization = Localization
		self._configSaving = config.ConfigurationSaving or { Enabled = false, FolderName = "Hydrogen", FileName = "Configuration" }

		local themeData, themeName = Themes.Resolve(config.Theme or "Dark")
		self._theme = themeData
		self._themeName = themeName

		local gui = Instance.new("ScreenGui")
		gui.Name = "HydrogenUI_" .. tostring(config.Name or "Window")
		gui.ResetOnSpawn = false
		gui.IgnoreGuiInset = true
		gui.DisplayOrder = 999999
		gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		pcall(function()
			(gui :: any).ClipToDeviceSafeArea = false
		end)
		gui.Parent = Compatibility.GetGuiParent()
		self._gui = gui

		self._notifications = Notifications.new(gui, function() return self._theme end)

		local vpX, vpY = resolveViewportSize()
		local winW = math.clamp(math.floor(vpX * 0.85), 360, 640)
		local winH = math.clamp(math.floor(vpY * 0.78), 260, 440)

		local main = Instance.new("Frame")
		main.Name = "MainWindow"
		main.AnchorPoint = Vector2.new(0.5, 0.5)
		main.Position = UDim2.fromScale(0.5, 0.5)
		main.Size = UDim2.fromOffset(winW, winH)
		main.BackgroundColor3 = self._theme.Background
		main.BorderSizePixel = 0
		main.ZIndex = 10
		main.Parent = gui
		Utilities.AddCorner(main, 12)
		local mainStroke = Utilities.AddStroke(main, self._theme.Border, 1, 0.2)
		Utilities.AddDropShadow(main)
		self._main = main

		-- Botão flutuante arrastável (mobile e desktop)
		local floatBtn = Instance.new("TextButton")
		floatBtn.Name = "HydrogenFloat"
		floatBtn.Position = UDim2.fromOffset(18, math.floor(vpY * 0.45))
		floatBtn.Size = UDim2.fromOffset(46, 46)
		floatBtn.BackgroundColor3 = self._theme.SecondaryBackground
		floatBtn.Font = Enum.Font.GothamBold
		floatBtn.TextSize = 18
		floatBtn.TextColor3 = self._theme.Accent
		floatBtn.Text = "H"
		floatBtn.Visible = false
		floatBtn.ZIndex = 90
		floatBtn.Parent = gui
		Utilities.AddCorner(floatBtn, 23)
		Utilities.AddStroke(floatBtn, self._theme.Accent, 1.5, 0.2)
		self._floatBtn = floatBtn

		-- Topbar
		local topbar = Instance.new("Frame")
		topbar.Size = UDim2.new(1, 0, 0, 46)
		topbar.BackgroundColor3 = self._theme.SecondaryBackground
		topbar.BorderSizePixel = 0
		topbar.ZIndex = 12
		topbar.Parent = main
		Utilities.AddCorner(topbar, 12)
		self._topbar = topbar

		local topFix = Instance.new("Frame")
		topFix.AnchorPoint = Vector2.new(0, 1)
		topFix.Position = UDim2.new(0, 0, 1, 0)
		topFix.Size = UDim2.new(1, 0, 0, 12)
		topFix.BackgroundColor3 = self._theme.SecondaryBackground
		topFix.BorderSizePixel = 0
		topFix.ZIndex = 11
		topFix.Parent = topbar

		local accentDot = Instance.new("Frame")
		accentDot.AnchorPoint = Vector2.new(0, 0.5)
		accentDot.Position = UDim2.new(0, 14, 0.5, 0)
		accentDot.Size = UDim2.fromOffset(10, 10)
		accentDot.BackgroundColor3 = self._theme.Accent
		accentDot.BorderSizePixel = 0
		accentDot.ZIndex = 13
		accentDot.Parent = topbar
		Utilities.AddCorner(accentDot, 5)

		local titleLbl = Instance.new("TextLabel")
		titleLbl.Position = UDim2.new(0, 32, 0, 0)
		titleLbl.Size = UDim2.new(0.45, 0, 1, 0)
		titleLbl.BackgroundTransparency = 1
		titleLbl.Font = Enum.Font.GothamBold
		titleLbl.TextSize = 14
		titleLbl.TextXAlignment = Enum.TextXAlignment.Left
		titleLbl.TextColor3 = self._theme.Text
		titleLbl.Text = tostring(config.Name or "Hydrogen")
		titleLbl.ZIndex = 13
		titleLbl.Parent = topbar
		self._titleLbl = titleLbl

		local searchBox = Instance.new("TextBox")
		searchBox.AnchorPoint = Vector2.new(1, 0.5)
		searchBox.Position = UDim2.new(1, -86, 0.5, 0)
		searchBox.Size = UDim2.fromOffset(130, 26)
		searchBox.BackgroundColor3 = self._theme.Background
		searchBox.Font = Enum.Font.Gotham
		searchBox.TextSize = 11
		searchBox.TextColor3 = self._theme.Text
		searchBox.PlaceholderText = Localization:Translate("Search")
		searchBox.Text = ""
		searchBox.ZIndex = 13
		searchBox.Parent = topbar
		Utilities.AddCorner(searchBox, 6)
		self._searchBox = searchBox

		local minBtn = Instance.new("TextButton")
		minBtn.AnchorPoint = Vector2.new(1, 0.5)
		minBtn.Position = UDim2.new(1, -46, 0.5, 0)
		minBtn.Size = UDim2.fromOffset(28, 26)
		minBtn.BackgroundColor3 = self._theme.Background
		minBtn.Font = Enum.Font.GothamBold
		minBtn.TextSize = 14
		minBtn.TextColor3 = self._theme.Text
		minBtn.Text = "—"
		minBtn.ZIndex = 13
		minBtn.Parent = topbar
		Utilities.AddCorner(minBtn, 6)

		local closeBtn = Instance.new("TextButton")
		closeBtn.AnchorPoint = Vector2.new(1, 0.5)
		closeBtn.Position = UDim2.new(1, -12, 0.5, 0)
		closeBtn.Size = UDim2.fromOffset(28, 26)
		closeBtn.BackgroundColor3 = Color3.fromRGB(220, 38, 38)
		closeBtn.Font = Enum.Font.GothamBold
		closeBtn.TextSize = 12
		closeBtn.TextColor3 = Color3.new(1, 1, 1)
		closeBtn.Text = "X"
		closeBtn.ZIndex = 13
		closeBtn.Parent = topbar
		Utilities.AddCorner(closeBtn, 6)

		-- Sidebar
		local sidebarW = math.clamp(math.floor(winW * 0.27), 120, 175)
		local sidebar = Instance.new("Frame")
		sidebar.Position = UDim2.fromOffset(0, 46)
		sidebar.Size = UDim2.new(0, sidebarW, 1, -46)
		sidebar.BackgroundColor3 = self._theme.SecondaryBackground
		sidebar.BorderSizePixel = 0
		sidebar.ZIndex = 11
		sidebar.Parent = main
		Utilities.AddCorner(sidebar, 12)
		self._sidebar = sidebar

		local sidebarList = Instance.new("ScrollingFrame")
		sidebarList.Size = UDim2.new(1, 0, 1, 0)
		sidebarList.BackgroundTransparency = 1
		sidebarList.ScrollBarThickness = 2
		sidebarList.ZIndex = 12
		sidebarList.Parent = sidebar
		self._sidebarList = sidebarList

		local sideLayout = Instance.new("UIListLayout")
		sideLayout.Padding = UDim.new(0, 4)
		sideLayout.Parent = sidebarList
		Utilities.AddPadding(sidebarList, 8, 8, 6, 6)

		local contentHolder = Instance.new("Frame")
		contentHolder.Position = UDim2.fromOffset(sidebarW, 46)
		contentHolder.Size = UDim2.new(1, -sidebarW, 1, -46)
		contentHolder.BackgroundTransparency = 1
		contentHolder.ZIndex = 11
		contentHolder.Parent = main
		self._contentHolder = contentHolder

		searchBox.Focused:Connect(function() InputManager:SetInputLock(true) end)
		searchBox.FocusLost:Connect(function() InputManager:SetInputLock(false) end)
		searchBox:GetPropertyChangedSignal("Text"):Connect(function()
			local q = string.lower(searchBox.Text)
			for _, tab in ipairs(self._tabs) do
				for _, el in ipairs(tab._elements) do
					if el._frame and el._flag then
						el._frame.Visible = el._visible and (q == "" or string.find(string.lower(tostring(el._flag)), q, 1, true) ~= nil)
					end
				end
			end
		end)

		minBtn.MouseButton1Click:Connect(function() self:SetVisibility(false) end)
		closeBtn.MouseButton1Click:Connect(function() self:Unload() end)

		-- Dragging da janela e do botão flutuante com origem em pixels reais + clamp
		local dragging, dragStart, dragOriginPx = false, Vector2.zero, Vector2.zero
		local floatDragging, floatStart, floatOriginPx, floatMoved = false, Vector2.zero, Vector2.zero, false
		local uis = Compatibility.Services.UserInputService

		topbar.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				dragging = true
				dragStart = input.Position
				local absPos = main.AbsolutePosition
				local absSize = main.AbsoluteSize
				dragOriginPx = Vector2.new(
					absPos.X + absSize.X * main.AnchorPoint.X,
					absPos.Y + absSize.Y * main.AnchorPoint.Y
				)
			end
		end)

		floatBtn.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				floatDragging = true
				floatMoved = false
				floatStart = input.Position
				local absPos = floatBtn.AbsolutePosition
				floatOriginPx = Vector2.new(absPos.X, absPos.Y)
			end
		end)

		floatBtn.MouseButton1Click:Connect(function()
			if not floatMoved then
				self:SetVisibility(true)
			end
		end)

		local dragChanged = uis.InputChanged:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
				if dragging then
					local delta = input.Position - dragStart
					local cx, cy = clampPos(
						dragOriginPx.X + delta.X,
						dragOriginPx.Y + delta.Y,
						math.max(main.AbsoluteSize.X, 320),
						math.max(main.AbsoluteSize.Y, 220),
						main.AnchorPoint.X,
						main.AnchorPoint.Y
					)
					main.Position = UDim2.fromOffset(cx, cy)
				elseif floatDragging then
					local delta = input.Position - floatStart
					if delta.Magnitude > 6 then floatMoved = true end
					local cx, cy = clampPos(
						floatOriginPx.X + delta.X,
						floatOriginPx.Y + delta.Y,
						floatBtn.AbsoluteSize.X,
						floatBtn.AbsoluteSize.Y,
						0,
						0
					)
					floatBtn.Position = UDim2.fromOffset(cx, cy)
				end
			end
		end)

		local dragEnded = uis.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				dragging = false
				floatDragging = false
			end
		end)

		local toggleKey = Utilities.ParseKeyCode(config.ToggleKeybind or "RightShift") or Enum.KeyCode.RightShift
		local toggleId = ("win_toggle_%d"):format(os.clock() * 100000)
		InputManager:RegisterKeybind(toggleId, toggleKey, "Toggle", function()
			if not self._destroyed then self:SetVisibility(not self._visible) end
		end)

		local unsubLocale = Localization:OnLocaleChanged(function()
			if not self._destroyed then searchBox.PlaceholderText = Localization:Translate("Search") end
		end)

		self._cleanupList = {
			function()
				dragChanged:Disconnect()
				dragEnded:Disconnect()
				InputManager:Unregister(toggleId)
				unsubLocale()
			end,
		}

		self._topFix = topFix
		self._accentDot = accentDot
		self._mainStroke = mainStroke
		return self
	end

	function Window:GetTheme() return self._theme end
	function Window:_selectTab(targetTab)
		self._activeTab = targetTab
		for _, tab in ipairs(self._tabs) do tab:_setActive(tab == targetTab) end
	end
	function Window:CreateTab(name: string, icon: string?)
		local tab = Tab.new(self, name, icon)
		table.insert(self._tabs, tab)
		if #self._tabs == 1 then self:_selectTab(tab) end
		return tab
	end
	function Window:Notify(config: table)
		if not self._destroyed then self._notifications:Notify(config) end
	end
	function Window:SetVisibility(visible: boolean)
		if self._destroyed then return end
		self._visible = not not visible
		self._main.Visible = self._visible
		self._floatBtn.Visible = not self._visible
	end
	function Window:IsVisible(): boolean
		return self._visible and not self._destroyed
	end
	function Window:ChangeTheme(themeOrTable: any)
		if self._destroyed then return end
		local resolved, name = Themes.Resolve(themeOrTable)
		self._theme = resolved
		self._themeName = name
		self._main.BackgroundColor3 = resolved.Background
		self._mainStroke.Color = resolved.Border
		self._topbar.BackgroundColor3 = resolved.SecondaryBackground
		self._topFix.BackgroundColor3 = resolved.SecondaryBackground
		self._accentDot.BackgroundColor3 = resolved.Accent
		self._sidebar.BackgroundColor3 = resolved.SecondaryBackground
		self._titleLbl.TextColor3 = resolved.Text
		self._searchBox.BackgroundColor3 = resolved.Background
		self._searchBox.TextColor3 = resolved.Text
		self._floatBtn.BackgroundColor3 = resolved.SecondaryBackground
		self._floatBtn.TextColor3 = resolved.Accent
		for _, el in ipairs(self._themedElements) do
			if not el._destroyed and el._applyTheme then pcall(el._applyTheme, el, resolved) end
		end
		for _, tab in ipairs(self._tabs) do tab:_setActive(tab == self._activeTab) end
	end
	function Window:SetLocale(localeId: string) Localization:SetLocale(localeId) end
	function Window:SetTranslator(fn: ((string) -> string)?) Localization:SetTranslator(fn) end
	function Window:RegisterTranslations(tableMap: table) Localization:RegisterTranslations(tableMap) end
	function Window:Save(name: string?) return Configuration.Save(self, name) end
	function Window:Load(name: string?) return Configuration.Load(self, name) end
	function Window:ResetDefaults()
		for _, el in pairs(self._elementsByFlag) do
			if el and not el._destroyed and el.Set and el._default ~= nil then pcall(el.Set, el, el._default) end
		end
	end
	function Window:ListConfigs() return Configuration.List(self) end
	function Window:DeleteConfig(name: string) return Configuration.Delete(self, name) end
	function Window:Unload()
		if self._destroyed then return end
		self._destroyed = true
		for _, fn in ipairs(self._cleanupList) do pcall(fn) end
		table.clear(self._cleanupList)
		self._notifications:Destroy()
		pcall(function() self._gui:Destroy() end)
		self._core:_removeWindow(self)
	end

	return Window
end

-- ============================================================================
-- Core.lua
-- ============================================================================
Modules["Core"] = function()
	local Compatibility = requireModule("Compatibility")
	local Animations = requireModule("Animations")
	local InputManager = requireModule("InputManager")
	local Window = requireModule("Window")

	local Hydrogen = {
		Version = "2.2.0",
		Compatibility = Compatibility,
		_windows = {},
		_initialized = false,
	}

	function Hydrogen:_removeWindow(win)
		local idx = table.find(self._windows, win)
		if idx then table.remove(self._windows, idx) end
	end
	function Hydrogen:CreateWindow(config: table)
		self._initialized = true
		local win = Window.new(self, config)
		table.insert(self._windows, win)
		return win
	end
	function Hydrogen:Notify(config: table)
		local target = self._windows[#self._windows]
		if target then target:Notify(config) end
	end
	function Hydrogen:LoadConfiguration(name: string?)
		local target = self._windows[#self._windows]
		if not target then return false, "No active Hydrogen window." end
		return target:Load(name)
	end
	function Hydrogen:SetVisibility(visible: boolean)
		for _, win in ipairs(self._windows) do win:SetVisibility(visible) end
	end
	function Hydrogen:IsVisible(): boolean
		for _, win in ipairs(self._windows) do
			if win:IsVisible() then return true end
		end
		return false
	end
	function Hydrogen:Destroy()
		local copy = table.clone(self._windows)
		for _, win in ipairs(copy) do win:Unload() end
		table.clear(self._windows)
		InputManager:Destroy()
		Animations.Cleanup()
		self._initialized = false
	end

	local env = Compatibility.GetEnv()
	if type(env) == "table" then env.Hydrogen = Hydrogen end
	return Hydrogen
end

HydrogenBundle = requireModule("Core")
return HydrogenBundle
