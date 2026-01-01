local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Janitor = require(ReplicatedStorage.Packages.Janitor)
local Input = require(ReplicatedStorage.Shared.Modules.Platform.Input)
local Network = require(ReplicatedStorage.Shared.Modules.Core.Network)
local Tag = require(ReplicatedStorage.Shared.Modules.Core.Tag)
local PreviewHandler = require(ReplicatedStorage.Shared.Classes.PreviewHandler)
local PlacementUtils = require(script.Parent.PlacementUtils)
local UIManager = require(ReplicatedStorage.UI)

local PlacementClient = {}

local plr = Players.LocalPlayer
local mouse = plr:GetMouse()
local camera = workspace.CurrentCamera

local previewHandler = PreviewHandler.new(PlacementUtils.GRID_SIZE)
local janitor = Janitor.new()

local currentModel = nil
local lastCFrame = nil
local mode = "Placing"
local hoveredForDeletion = nil
local selectionBox = nil

local function updateSelectionBox(target)
	if selectionBox then
		selectionBox:Destroy()
		selectionBox = nil
	end

	if target then
		selectionBox = Instance.new("SelectionBox")
		selectionBox.Adornee = target
		selectionBox.Color3 = Color3.fromRGB(255, 25, 25)
		selectionBox.LineThickness = 0.05
		selectionBox.Parent = target
	end
end

function PlacementClient:EnterPlacingMode()
	if mode == "Placing" then return end
	mode = "Placing"
	updateSelectionBox(nil)
	hoveredForDeletion = nil
end

function PlacementClient:EnterDeletionMode()
	if mode == "Deleting" then return end
	mode = "Deleting"
	currentModel = nil
	previewHandler:SetModel(nil)
	UIManager.BlockSelected:Fire(nil)
end

function PlacementClient:ToggleDeletionMode()
	if mode == "Deleting" then
		self:EnterPlacingMode()
	else
		self:EnterDeletionMode()
	end
end

function PlacementClient:Init()
	UIManager:Init(plr.PlayerGui)

	janitor:Add(UIManager.BlockSelected:Connect(function(selectedModel)
		currentModel = selectedModel
		mouse.TargetFilter = nil
		previewHandler:SetModel(currentModel)
		mouse.TargetFilter = previewHandler.previewModel

		if selectedModel then
			PlacementClient:EnterPlacingMode()
		end
	end))

	janitor:Add(UIManager.DeleteButtonToggled:Connect(function()
		PlacementClient:ToggleDeletionMode()
	end))

	janitor:Add(RunService.RenderStepped:Connect(function()
		if mode == "Placing" then
			if currentModel then
				lastCFrame = previewHandler:Update(mouse.Hit.Position, mouse.TargetSurface, mouse.Target)
			else
				previewHandler:Hide()
			end
		elseif mode == "Deleting" then
			local ray = camera:ViewportPointToRay(mouse.X, mouse.Y)
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Whitelist
			params.FilterDescendantsInstances = {workspace}

			local result = workspace:Raycast(ray.Origin, ray.Direction * 200, params)
			local hit = result and result.Instance

			local targetModel = nil
			if hit and hit.Parent and Tag.has(hit, "PlaceableBlock") then
				targetModel = hit.Parent
			end

			if hoveredForDeletion ~= targetModel then
				hoveredForDeletion = targetModel
				updateSelectionBox(targetModel)
			end
		end
	end))

	janitor:Add(Input.InputBegan:Connect(function(inputObject, isGuiInput)
		if isGuiInput or inputObject.UserInputType ~= Enum.UserInputType.MouseButton1 then
			return
		end

		if mode == "Placing" and currentModel and lastCFrame then
			Network:Fire(PlacementUtils.PLACE_REMOTE_NAME, currentModel.Name, lastCFrame)
		elseif mode == "Deleting" and hoveredForDeletion then
			Network:Fire(PlacementUtils.DELETE_REMOTE_NAME, hoveredForDeletion)
		end
	end))

	janitor:Add(function()
		previewHandler:Destroy()
	end)

	return janitor
end

return PlacementClient