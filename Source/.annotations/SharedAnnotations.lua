---@meta _

--#region Utility annotations

--- Utility class representing map coordinates.
---@class (exact) MapCoord
---@field x number X-coordinate on the map [0.0–100.0].
---@field y number Y-coordinate on the map [0.0–100.0].
--#endregion

--#region Blizzard tables annotations

--- Format of elements in [ITEM_QUALITY_COLORS](https://www.townlong-yak.com/framexml/latest/Blizzard_Colors/ColorManager.lua#19) table
---@class (exact) ItemQualityColorData : table
---@field r number
---@field g number
---@field b number
---@field hex string Color HEX markup
---@field color colorRGBA
--#endregion

--#region FrameXML annotations

--- `VerticalLayoutFrame` ([Blizzard template](https://www.townlong-yak.com/framexml/live/Blizzard_SharedXML/LayoutFrame.xml)).
---@class VerticalLayoutFrame : Frame, LayoutMixin, VerticalLayoutMixin
---@field spacing number Spacing is the number of pixels between child elements

--- `HorizontalLayoutFrame` ([Blizzard template](https://www.townlong-yak.com/framexml/live/Blizzard_SharedXML/LayoutFrame.xml)).
---@class HorizontalLayoutFrame : Frame, LayoutMixin, HorizontalLayoutMixin
---@field fixedHeight number
---@field spacing number Spacing is the number of pixels between child elements

--- `MagicButtonTemplate` ([Blizzard template](https://www.townlong-yak.com/framexml/live/Blizzard_SharedXML/SharedUIPanelTemplates.xml#909)).
---@class MagicButton : Button, UIButtonFitToTextBehaviorMixin
---@field fitTextCanWidthDecrease boolean Whether the button width can decrease depending on the text width.
---@field fitTextWidthPadding number Extra padding around the text.
---@field Text FontString Button text.

--#endregion

--#region Blizzard Mixin annotations

--- `BaseLayoutMixin` ([Blizzard object](https://www.townlong-yak.com/framexml/live/Blizzard_SharedXML/LayoutFrame.lua#10)).
---@class BaseLayoutMixin
local BaseLayoutMixin = {}

--- Get all children of the `Layout`.
---@return Frame[] # List of children. Note: `Frame` here may not match the exact type of the objects.
function BaseLayoutMixin:GetLayoutChildren() end

--- `LayoutMixin` ([Blizzard object](https://www.townlong-yak.com/framexml/live/Blizzard_SharedXML/LayoutFrame.lua#197)).
---@class LayoutMixin : BaseLayoutMixin
local LayoutMixin = {}

--- Set proper layout for all children considering Layout parameters (paddings, offsets, etc.).
function LayoutMixin:Layout() end

--- `VerticalLayoutMixin` ([Blizzard object](https://www.townlong-yak.com/framexml/live/Blizzard_SharedXML/LayoutFrame.lua#264)).
---@class VerticalLayoutMixin
local VerticalLayoutMixin = {}

--- `HorizontalLayoutMixin` ([Blizzard object](https://www.townlong-yak.com/framexml/live/Blizzard_SharedXML/LayoutFrame.lua#361)).
---@class HorizontalLayoutMixin
local HorizontalLayoutMixin = {}

---@class LayoutChild Parameters and KeyValues added to frames put into LayoutMixin frames
---@field layoutIndex number KeyValue used to control frame order inside LayoutMixin frames.

--- `WeeklyRewardMixin` ([Blizzard object](https://www.townlong-yak.com/framexml/live/Blizzard_WeeklyRewardsUtil/Blizzard_WeeklyRewardsUtil.lua#100)).
---@class WeeklyRewardMixin
local WeeklyRewardMixin = {}

--- Check unlocked reward in the Great Vault of the desired type.
---@param activityType Enum.WeeklyRewardChestThresholdType  Type from `Enum.WeeklyRewardChestThresholdType`.
---@return boolean # True if player has at least 1 unlocked reward, false otherwise.
function WeeklyRewardMixin:HasUnlockedRewards(activityType) end

--- Get max possible number of rewards in the Great Vault of the desired type.
---@param activityType Enum.WeeklyRewardChestThresholdType Type from `Enum.WeeklyRewardChestThresholdType`.
---@return number # Max possible number of rewards.
function WeeklyRewardMixin:GetMaxNumRewards(activityType) end

--- Get number of unlocked rewards in the Great Vault of the desired type.
---@param activityType Enum.WeeklyRewardChestThresholdType Type from `Enum.WeeklyRewardChestThresholdType`.
---@return number # Number of unlocked rewards.
function WeeklyRewardMixin:GetNumUnlockedRewards(activityType) end

--- `UIButtonFitToTextBehaviorMixin` ([Blizzard object](https://www.townlong-yak.com/framexml/live/Blizzard_SharedXML/SecureUIPanelTemplates.lua#210)).
---@class UIButtonFitToTextBehaviorMixin
local UIButtonFitToTextBehaviorMixin = {}

--- Set `text` and adjust the button width to fit item.
---@param text string Button text.
function UIButtonFitToTextBehaviorMixin:SetTextToFit(text) end

--- `TreeNodeMixin` ([Blizzard object](https://www.townlong-yak.com/framexml/live/Blizzard_SharedXML/TreeListDataProvider.lua#16)). An element of `TreeDataProviderMixin`.
---@class TreeNodeMixin
local TreeNodeMixin = {}

--- Get the data passed to `Insert`.
---@return any
function TreeNodeMixin:GetData() end

--- Get the nesting level.
---@return number # `1` for the top level.
function TreeNodeMixin:GetDepth() end

--- Get the parent node.
---@return TreeNodeMixin? # The hidden root node for the top level.
function TreeNodeMixin:GetParent() end

--- Get the nested nodes, including collapsed ones.
---@return TreeNodeMixin[]
function TreeNodeMixin:GetNodes() end

--- Add a nested node to the end.
---@param data any
---@return TreeNodeMixin
function TreeNodeMixin:Insert(data) end

--- Add a nested node at the position.
---@param data any
---@param insertIndex number
---@return TreeNodeMixin
function TreeNodeMixin:InsertNodeAtIndex(data, insertIndex) end

--- Whether the nested nodes are hidden.
---@return boolean? # `nil` until it's set for the first time: nodes are expanded by default.
function TreeNodeMixin:IsCollapsed() end

--- Hide or show the nested nodes.
---@param collapsed boolean
---@param affectChildren boolean? Whether to set the same state for all nested nodes. By default they keep their own.
---@param skipInvalidate boolean? Whether to skip updating the list.
function TreeNodeMixin:SetCollapsed(collapsed, affectChildren, skipInvalidate) end

--- Switch the collapsed state.
---@param affectChildren boolean? Whether to set the same state for all nested nodes. By default they keep their own.
---@param skipInvalidate boolean? Whether to skip updating the list.
---@return boolean # New collapsed state.
function TreeNodeMixin:ToggleCollapsed(affectChildren, skipInvalidate) end

--#endregion
