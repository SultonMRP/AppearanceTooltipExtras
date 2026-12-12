-- Sister hook for AppearanceTooltip. Slider on their canvas. Scale their
-- named preview only. Do not change their SetPoint (Attach to the / comparison).

local ADDON = ...
local PARENT = "AppearanceTooltip"
local MIN_SCALE, MAX_SCALE, STEP = 0.1, 1, 0.01
local db
local applying
local hooked

local function Secret(v)
	return issecretvalue ~= nil and issecretvalue(v)
end

local function ParentReady()
	if C_AddOns and C_AddOns.IsAddOnLoaded then
		local ok, loaded = pcall(C_AddOns.IsAddOnLoaded, PARENT)
		if ok and not Secret(loaded) and loaded then
			return true
		end
	end
	if IsAddOnLoaded then
		local ok, loaded = pcall(IsAddOnLoaded, PARENT)
		if ok and not Secret(loaded) and loaded then
			return true
		end
	end
	return false
end

local function InCombat()
	if InCombatLockdown then
		local ok, locked = pcall(InCombatLockdown)
		if ok and (Secret(locked) or locked) then
			return true
		end
	end
	if UnitAffectingCombat then
		local ok, fighting = pcall(UnitAffectingCombat, "player")
		if ok and (Secret(fighting) or fighting) then
			return true
		end
	end
	return false
end

local function PlayerDead()
	if UnitIsFeignDeath then
		local ok, feign = pcall(UnitIsFeignDeath, "player")
		if ok and not Secret(feign) and feign then
			return false
		end
	end
	if UnitIsGhost then
		local ok, ghost = pcall(UnitIsGhost, "player")
		if ok and (Secret(ghost) or ghost) then
			return true
		end
	end
	if UnitIsDeadOrGhost then
		local ok, dead = pcall(UnitIsDeadOrGhost, "player")
		if ok and (Secret(dead) or dead) then
			return true
		end
	end
	if UnitIsDead then
		local ok, dead = pcall(UnitIsDead, "player")
		if ok and (Secret(dead) or dead) then
			return true
		end
	end
	return false
end

local function Clamp(value)
	if Secret(value) then
		return MAX_SCALE
	end
	local ok, n = pcall(tonumber, value)
	if not ok or Secret(n) or not n then
		return MAX_SCALE
	end
	if n < MIN_SCALE then
		return MIN_SCALE
	end
	if n > MAX_SCALE then
		return MAX_SCALE
	end
	return math.floor(n / STEP + 0.5) * STEP
end

local function EnsureDB()
	if type(AppearanceTooltipExtrasDB) ~= "table" then
		AppearanceTooltipExtrasDB = {}
	end
	db = AppearanceTooltipExtrasDB
	db.scale = Clamp(db.scale)
	return db
end

local function Preview()
	if not ParentReady() then
		return
	end
	return _G.AppearanceTooltipTooltip
end

local function PreviewProtected(tip)
	if type(tip) ~= "table" or type(tip.IsProtected) ~= "function" then
		return false
	end
	local ok, prot = pcall(tip.IsProtected, tip)
	if not ok or Secret(prot) or prot then
		return true
	end
	return false
end

local function ApplyScale()
	if applying or not ParentReady() then
		return
	end
	local tip = Preview()
	if type(tip) ~= "table" or type(tip.SetScale) ~= "function" then
		return
	end
	if PreviewProtected(tip) and InCombat() then
		return
	end
	EnsureDB()
	local scale = db.scale
	if Secret(scale) then
		return
	end
	applying = true
	pcall(tip.SetScale, tip, scale)
	applying = false
end

local function HookPreview()
	if not ParentReady() then
		return
	end
	local tip = Preview()
	if type(tip) ~= "table" or hooked then
		return
	end
	hooked = true
	if tip.HookScript then
		pcall(tip.HookScript, tip, "OnShow", ApplyScale)
	end
	if hooksecurefunc then
		pcall(hooksecurefunc, tip, "SetPoint", ApplyScale)
		pcall(hooksecurefunc, tip, "SetParent", ApplyScale)
	end
	ApplyScale()
end

local function Percent(value)
	return math.floor(Clamp(value) * 100 + 0.5) .. "%"
end

local function MakeStepper(parent)
	if InCombat() or PlayerDead() then
		return
	end
	if not MinimalSliderWithSteppersMixin then
		return
	end
	local ok, slider = pcall(CreateFrame, "Frame", "AppearanceTooltipExtrasScale", parent, "MinimalSliderWithSteppersTemplate")
	if not ok or type(slider) ~= "table" or not slider.Init then
		return
	end
	slider:SetWidth(240)
	local right = MinimalSliderWithSteppersMixin.Label and MinimalSliderWithSteppersMixin.Label.Right
	local formatters = {}
	if right and CreateMinimalSliderFormatter then
		formatters[right] = CreateMinimalSliderFormatter(right, Percent)
	end
	local steps = math.floor((MAX_SCALE - MIN_SCALE) / STEP + 0.5)
	slider:Init(EnsureDB().scale, MIN_SCALE, MAX_SCALE, steps, formatters)
	slider:RegisterCallback(MinimalSliderWithSteppersMixin.Event.OnValueChanged, function(_, value)
		if Secret(value) then
			return
		end
		EnsureDB().scale = Clamp(value)
		ApplyScale()
	end, slider)
	slider:HookScript("OnShow", function(self)
		if self.SetValue then
			self:SetValue(EnsureDB().scale)
		end
	end)
	return slider
end

local function MakeFallback(parent)
	if InCombat() or PlayerDead() then
		return
	end
	local ok, slider = pcall(CreateFrame, "Slider", "AppearanceTooltipExtrasScale", parent, "OptionsSliderTemplate")
	if not ok or type(slider) ~= "table" or not slider.SetMinMaxValues then
		return
	end
	slider:SetWidth(240)
	slider:SetHeight(17)
	slider:SetMinMaxValues(MIN_SCALE * 100, MAX_SCALE * 100)
	slider:SetValueStep(1)
	if slider.SetObeyStepOnDrag then
		slider:SetObeyStepOnDrag(true)
	end
	local name = slider:GetName()
	if _G[name .. "Low"] then
		_G[name .. "Low"]:SetText("10%")
	end
	if _G[name .. "High"] then
		_G[name .. "High"]:SetText("100%")
	end
	if _G[name .. "Text"] then
		_G[name .. "Text"]:SetText("")
	end
	slider:SetScript("OnShow", function(self)
		self._silent = true
		self:SetValue(EnsureDB().scale * 100)
		self._silent = false
	end)
	slider:SetScript("OnValueChanged", function(self, value)
		if self._silent or Secret(value) then
			return
		end
		EnsureDB().scale = Clamp(value / 100)
		ApplyScale()
	end)
	return slider
end

local function OptionsPanel()
	if not ParentReady() then
		return
	end
	local dd = _G.AppearanceTooltipOptionsanchorDropdown
	if type(dd) == "table" and dd.GetParent then
		local p = dd:GetParent()
		if type(p) == "table" then
			return p
		end
	end
	local last = _G.AppearanceTooltipOptionsCheckbyComparison
	if type(last) == "table" and last.GetParent then
		return last:GetParent()
	end
end

local function AnchorAfter()
	if not ParentReady() then
		return
	end
	local last = _G.AppearanceTooltipOptionsCheckbyComparison
	if type(last) == "table" then
		return last
	end
	return _G.AppearanceTooltipOptionsanchorDropdown
end

local function HookAnchorDropdown()
	if not ParentReady() then
		return
	end
	local dd = _G.AppearanceTooltipOptionsanchorDropdown
	if type(dd) ~= "table" or dd._ateHooked then
		return
	end
	dd._ateHooked = true
	if hooksecurefunc then
		pcall(hooksecurefunc, "UIDropDownMenu_SetSelectedValue", function(frame)
			if frame == dd then
				ApplyScale()
			end
		end)
	end
end

local function InjectOptions()
	if _G.AppearanceTooltipExtrasScale then
		return
	end
	if not ParentReady() or InCombat() or PlayerDead() then
		return
	end
	local panel = OptionsPanel()
	local after = AnchorAfter()
	if type(panel) ~= "table" or type(after) ~= "table" then
		return
	end
	local label = panel:CreateFontString("AppearanceTooltipExtrasScaleLabel", "ARTWORK", "GameFontHighlight")
	label:SetPoint("TOPLEFT", after, "BOTTOMLEFT", 0, -16)
	label:SetText("Scale")
	local slider = MakeStepper(panel) or MakeFallback(panel)
	if not slider then
		return
	end
	slider:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -8)
	HookAnchorDropdown()
end

local boot = CreateFrame("Frame")
boot:RegisterEvent("ADDON_LOADED")
boot:RegisterEvent("PLAYER_LOGIN")
boot:RegisterEvent("PLAYER_REGEN_ENABLED")
boot:RegisterEvent("PLAYER_ALIVE")
boot:RegisterEvent("PLAYER_UNGHOST")
boot:SetScript("OnEvent", function(_, event, name)
	if event == "ADDON_LOADED" then
		if name == ADDON then
			EnsureDB()
		end
		if name == ADDON or name == PARENT then
			HookPreview()
			InjectOptions()
		end
	elseif event == "PLAYER_LOGIN" then
		HookPreview()
		InjectOptions()
		ApplyScale()
	elseif event == "PLAYER_REGEN_ENABLED" or event == "PLAYER_ALIVE" or event == "PLAYER_UNGHOST" then
		InjectOptions()
		ApplyScale()
	end
end)

local settings = _G.SettingsPanel
if type(settings) == "table" and settings.HookScript then
	settings:HookScript("OnShow", InjectOptions)
end
