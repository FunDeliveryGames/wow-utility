local _, AddonTbl = ...

---@class SettingsCore
local SettingsCore = AddonTbl.SettingsCore
---@type SettingsCorePrivate
local private = SettingsCore.Private

---@param category table
---@return SettingsCorePage
local function CreatePage(category)
    return Mixin({ category = category }, private.PageMixin)
end

---@return table
local function GetRootCategory()
    return assert(private.rootCategory, "[SettingsCore] Create the root page first.")
end

--- Add a page with setting rows under the root page.
---@param name string
---@param build fun(page: SettingsCorePage) Adds the rows.
---@return SettingsCorePage
function SettingsCore:AddPage(name, build)
    local page = CreatePage((Settings.RegisterVerticalLayoutSubcategory(GetRootCategory(), name)))
    build(page)
    Settings.RegisterAddOnCategory(page.category)

    return page
end

--- Add the standard "Options" page.
---@param build fun(page: SettingsCorePage)
---@return SettingsCorePage
function SettingsCore:AddOptionsPage(build)
    return self:AddPage(_G["OPTIONS"], build)
end

--- Add a page with the addon's own frame under the root page.
---@param name string
---@param frame Frame
---@return SettingsCorePage # Has no rows: only for `Open` and `IsPageShown`.
function SettingsCore:AddCanvasPage(name, frame)
    local category = Settings.RegisterCanvasLayoutSubcategory(GetRootCategory(), frame, name)
    Settings.RegisterAddOnCategory(category)

    return { category = category }
end

--- Open the Blizzard Options window.
---@param page SettingsCorePage? Default: the root page.
function SettingsCore:Open(page)
    if not (Settings and Settings.OpenToCategory) then
        return
    end

    local category = page and page.category or GetRootCategory()
    Settings.OpenToCategory(category:GetID())
end

--- Whether the page is on screen.
---@param page SettingsCorePage?
---@return boolean
function SettingsCore:IsPageShown(page)
    if not (page and SettingsPanel and SettingsPanel:IsShown() and SettingsPanel.GetCurrentCategory) then
        return false
    end

    return SettingsPanel:GetCurrentCategory() == page.category
end
