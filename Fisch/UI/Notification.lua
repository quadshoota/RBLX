local Cloneref = cloneref or clonereference or function(Instance)
	return Instance
end
local protectgui=protectgui or(syn and syn.protect_gui)or function()end

local CoreGui = Cloneref(game:GetService("CoreGui"))
local TweenService = Cloneref(game:GetService("TweenService"))
local TextService = Cloneref(game:GetService("TextService"))

local NotificationLibrary = {}
local ActiveNotifications = {}
local NotificationCounter = 0
local ScreenGui
local Container

local function RandomString(Length)
	local Memory = tonumber(tostring({}):match("(%x+)$"), 16) or 0
	local Seed = (Memory * 31 + tick() * 1e4 + os.clock() * 1e7) % 9007199254740992
	local Generator = Random.new(Seed)
	local Characters = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
	local Result = {}
	for Index = 1, Length do
		local CharacterIndex = Generator:NextInteger(1, #Characters)
		Result[Index] = string.sub(Characters, CharacterIndex, CharacterIndex)
	end
	return table.concat(Result)
end

if getgenv().ZenithNotifyGuiName == nil then
	getgenv().ZenithNotifyGuiName = RandomString(10)
end

local function SafeParentUI(Instance, Parent)
	if not pcall(function()
		Instance.Parent = typeof(Parent or CoreGui) == "function" and (Parent or CoreGui)() or (Parent or CoreGui)
	end) or not Instance.Parent then
		pcall(function()
			Instance.Parent = CoreGui
		end)
		if not Instance.Parent then
			warn("[Zenith Notify] UI parenting failed entirely.")
		end
	end
end

local function ParentUI(UI, SkipHiddenUI)
	if SkipHiddenUI then
		SafeParentUI(UI, CoreGui)
		return
	end
	pcall(protectgui, UI)
	SafeParentUI(UI, gethui)
end

local function EnsureUI()
	if ScreenGui and ScreenGui.Parent and Container and Container.Parent then
		return
	end

	local Parent
	local ParentSuccess, HiddenParent = pcall(function()
		return gethui and gethui() or CoreGui
	end)
	Parent = ParentSuccess and HiddenParent or CoreGui
	local Existing = Parent and Parent:FindFirstChild(getgenv().ZenithNotifyGuiName)
	if Existing then Existing:Destroy() end

	ScreenGui = Instance.new("ScreenGui")
	ScreenGui.Name = getgenv().ZenithNotifyGuiName
	ScreenGui.IgnoreGuiInset = true
	ScreenGui.ResetOnSpawn = false
	ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	ParentUI(ScreenGui)

	Container = Instance.new("Frame")
	Container.Name = "Container"
	Container.AnchorPoint = Vector2.new(1, 0)
	Container.Position = UDim2.new(1, -12, 0, 24)
	Container.Size = UDim2.new(0, 520, 1, -32)
	Container.BackgroundTransparency = 1
	Container.Parent = ScreenGui

	local Layout = Instance.new("UIListLayout")
	Layout.Name = "Layout"
	Layout.FillDirection = Enum.FillDirection.Vertical
	Layout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	Layout.VerticalAlignment = Enum.VerticalAlignment.Top
	Layout.Padding = UDim.new(0, 0)
	Layout.SortOrder = Enum.SortOrder.LayoutOrder
	Layout.Parent = Container
end

local function DestroyNotification(Notification)
	if not Notification or Notification.Closing then
		return
	end
	Notification.Closing = true

	local Card = Notification.Card
	local Slot = Notification.Slot
	if not Card or not Card.Parent then
		ActiveNotifications[Notification.Id] = nil
		if Slot then Slot:Destroy() end
		return
	end

	local ExitTween = TweenService:Create(Card, TweenInfo.new(0.32, Enum.EasingStyle.Quart, Enum.EasingDirection.In), {
		Position = UDim2.new(1, 24, 0, 0),
		BackgroundTransparency = 1
	})
	ExitTween:Play()
	ExitTween.Completed:Wait()

	ActiveNotifications[Notification.Id] = nil
	if Slot and Slot.Parent then
		Card.Visible = false
		local CollapseTween = TweenService:Create(Slot, TweenInfo.new(0.18, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
			Size = UDim2.new(0, Slot.AbsoluteSize.X, 0, 0)
		})
		CollapseTween:Play()
		CollapseTween.Completed:Wait()
		Slot:Destroy()
	else
		Card:Destroy()
	end
end

function NotificationLibrary:Create(Title, Message, Duration)
	EnsureUI()

	Title = tostring(Title or "Notification")
	Message = tostring(Message or "")
	Duration = math.max(tonumber(Duration) or 3, 0.1)
	local AccentColor = typeof(getgenv().SeparateColor) == "Color3" and getgenv().SeparateColor or Color3.fromRGB(255, 75, 95)
	NotificationCounter += 1

	local HorizontalPadding = 58
	local MinimumWidth = 400
	local MaximumWidth = 500
	local MaximumTextWidth = MaximumWidth - HorizontalPadding
	local DefaultTitleWidth = TextService:GetTextSize(Title, 15, Enum.Font.GothamBold, Vector2.new(math.huge, 21)).X
	local DefaultMessageWidth = TextService:GetTextSize(Message, 13, Enum.Font.Gotham, Vector2.new(math.huge, 21)).X
	local TitleTextSize = DefaultTitleWidth > MaximumTextWidth and 14 or 15
	local MessageTextSize = DefaultMessageWidth > MaximumTextWidth * 2.2 and 11
		or DefaultMessageWidth > MaximumTextWidth * 1.25 and 12
		or 13
	local TitleWidth = TextService:GetTextSize(Title, TitleTextSize, Enum.Font.GothamBold, Vector2.new(math.huge, 22)).X
	local MessageWidth = TextService:GetTextSize(Message, MessageTextSize, Enum.Font.Gotham, Vector2.new(math.huge, 22)).X
	local CardWidth = math.clamp(math.max(TitleWidth, MessageWidth) + HorizontalPadding, MinimumWidth, MaximumWidth)
	local AvailableTextWidth = CardWidth - 52
	local MeasuredLineHeight = TextService:GetTextSize("Ag", MessageTextSize, Enum.Font.Gotham, Vector2.new(math.huge, math.huge)).Y
	local MessageLineHeight = MeasuredLineHeight + 1
	local MessageLineCount = 0
	for _, Line in ipairs(string.split(Message, "\n")) do
		local LineWidth = TextService:GetTextSize(Line ~= "" and Line or " ", MessageTextSize, Enum.Font.Gotham, Vector2.new(math.huge, math.huge)).X
		MessageLineCount += math.max(1, math.ceil(LineWidth / AvailableTextWidth))
	end
	local MessageHeight = math.max(MessageLineHeight, MessageLineCount * MessageLineHeight)
	local MessageTop = 30
	local MessageToProgressGap = 7
	local ProgressHeight = 3
	local ProgressBottomPadding = 8
	local CardHeight = math.max(62, MessageTop + MessageHeight + MessageToProgressGap + ProgressHeight + ProgressBottomPadding)
	local AccentHeight = math.floor(CardHeight * 0.62)

	local Slot = Instance.new("Frame")
	Slot.Name = "NotificationSlot"
	Slot.LayoutOrder = NotificationCounter
	Slot.Size = UDim2.new(0, CardWidth, 0, CardHeight + 10)
	Slot.BackgroundTransparency = 1
	Slot.ClipsDescendants = false
	Slot.Parent = Container

	local Card = Instance.new("Frame")
	Card.Name = "Notification"
	Card.Position = UDim2.new(1, 24, 0, 0)
	Card.Size = UDim2.new(0, CardWidth, 0, CardHeight)
	Card.BackgroundColor3 = Color3.fromRGB(13, 13, 16)
	Card.BackgroundTransparency = 0.02
	Card.BorderSizePixel = 0
	Card.ClipsDescendants = true
	Card.Parent = Slot

	local Corner = Instance.new("UICorner")
	Corner.CornerRadius = UDim.new(0, 12)
	Corner.Parent = Card

	local Stroke = Instance.new("UIStroke")
	Stroke.Color = Color3.fromRGB(42, 42, 48)
	Stroke.Transparency = 0.15
	Stroke.Thickness = 1
	Stroke.Parent = Card

	local Accent = Instance.new("Frame")
	Accent.Name = "Accent"
	Accent.AnchorPoint = Vector2.new(0, 0.5)
	Accent.Position = UDim2.new(0, 5, 0.5, 0)
	Accent.Size = UDim2.new(0, 3, 0, AccentHeight)
	Accent.BackgroundColor3 = AccentColor
	Accent.BorderSizePixel = 0
	Accent.Parent = Card

	local AccentCorner = Instance.new("UICorner")
	AccentCorner.CornerRadius = UDim.new(1, 0)
	AccentCorner.Parent = Accent

	local TitleLabel = Instance.new("TextLabel")
	TitleLabel.Name = "Title"
	TitleLabel.Position = UDim2.new(0, 22, 0, 9)
	TitleLabel.Size = UDim2.new(1, -44, 0, 20)
	TitleLabel.BackgroundTransparency = 1
	TitleLabel.Font = Enum.Font.GothamBold
	TitleLabel.Text = Title
	TitleLabel.TextColor3 = Color3.fromRGB(250, 250, 250)
	TitleLabel.TextSize = TitleTextSize
	TitleLabel.TextTruncate = Enum.TextTruncate.AtEnd
	TitleLabel.TextXAlignment = Enum.TextXAlignment.Left
	TitleLabel.Parent = Card

	local MessageLabel = Instance.new("TextLabel")
	MessageLabel.Name = "Message"
	MessageLabel.Position = UDim2.new(0, 22, 0, MessageTop)
	MessageLabel.Size = UDim2.new(1, -44, 0, MessageHeight)
	MessageLabel.BackgroundTransparency = 1
	MessageLabel.Font = Enum.Font.Gotham
	MessageLabel.Text = Message
	MessageLabel.TextColor3 = Color3.fromRGB(166, 166, 174)
	MessageLabel.TextSize = MessageTextSize
	MessageLabel.LineHeight = MessageLineHeight / MessageTextSize
	MessageLabel.TextWrapped = true
	MessageLabel.TextXAlignment = Enum.TextXAlignment.Left
	MessageLabel.TextYAlignment = Enum.TextYAlignment.Top
	MessageLabel.Parent = Card

	local ProgressTrack = Instance.new("Frame")
	ProgressTrack.Name = "ProgressTrack"
	ProgressTrack.AnchorPoint = Vector2.new(0, 1)
	ProgressTrack.Position = UDim2.new(0, 22, 1, -8)
	ProgressTrack.Size = UDim2.new(1, -44, 0, 3)
	ProgressTrack.BackgroundColor3 = Color3.fromRGB(27, 27, 32)
	ProgressTrack.BorderSizePixel = 0
	ProgressTrack.Parent = Card

	local TrackCorner = Instance.new("UICorner")
	TrackCorner.CornerRadius = UDim.new(1, 0)
	TrackCorner.Parent = ProgressTrack

	local Progress = Instance.new("Frame")
	Progress.Name = "Progress"
	Progress.Size = UDim2.new(1, 0, 1, 0)
	Progress.BackgroundColor3 = AccentColor
	Progress.BorderSizePixel = 0
	Progress.Parent = ProgressTrack

	local ProgressCorner = Instance.new("UICorner")
	ProgressCorner.CornerRadius = UDim.new(1, 0)
	ProgressCorner.Parent = Progress

	local Notification = {
		Id = NotificationCounter,
		Slot = Slot,
		Card = Card,
		Closing = false
	}
	ActiveNotifications[Notification.Id] = Notification

	function Notification:Close()
		task.spawn(DestroyNotification, self)
	end

	TweenService:Create(Card, TweenInfo.new(0.4, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
		Position = UDim2.new(0, 0, 0, 0)
	}):Play()
	TweenService:Create(Progress, TweenInfo.new(Duration, Enum.EasingStyle.Linear), {
		Size = UDim2.new(0, 0, 1, 0)
	}):Play()

	task.delay(Duration, function()
		DestroyNotification(Notification)
	end)

	return Notification
end

function NotificationLibrary:Destroy()
	if ScreenGui then
		ScreenGui:Destroy()
	end
	table.clear(ActiveNotifications)
	ScreenGui = nil
	Container = nil
end

return NotificationLibrary