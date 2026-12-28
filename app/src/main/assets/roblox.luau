-- A small stand-in for the Roblox API. Nothing is drawn and there is no physics.
local clock, queue, sequence = 0, {}, 0

-- Scheduler: time is simulated, so waits finish instantly.
local mainThread
local function resume(thread, ...)
	local ok, err = coroutine.resume(thread, ...)
	if not ok then
		local report = if thread == mainThread then "error: " else "error in thread: "
		print(report .. debug.traceback(thread, tostring(err)))
	end
end
local function schedule(seconds, thread, args)
	sequence += 1
	table.insert(queue, { at = clock + math.max(seconds or 0, 0), id = sequence, thread = thread, args = args })
end
local task = {}
local function toThread(f)
	return if type(f) == "thread" then f else coroutine.create(f)
end
function task.spawn(f, ...)
	local thread = toThread(f)
	resume(thread, ...)
	return thread
end
function task.delay(seconds, f, ...)
	local thread = toThread(f)
	schedule(seconds, thread, table.pack(...))
	return thread
end
function task.defer(f, ...)
	return task.delay(0, f, ...)
end
function task.wait(seconds)
	local start = clock
	schedule(math.max(seconds or 0, 1 / 60), coroutine.running())
	coroutine.yield()
	return clock - start
end
function task.cancel(thread)
	coroutine.close(thread)
end

-- A userdata with its own typeof name
local typeNames = setmetatable({}, { __mode = "k" })
local nativeTypeof = typeof
local function typeof(value)
	return typeNames[value] or nativeTypeof(value)
end
getfenv(0).typeof = typeof

local function object(typeName, methods, meta)
	local proxy = newproxy(true)
	local m = getmetatable(proxy)
	typeNames[proxy] = typeName
	m.__index = methods
	for key, value in meta do
		m[key] = value
	end
	return proxy
end

local Signal = {}
Signal.__index = Signal
local function newSignal()
	return setmetatable({ list = {} }, Signal)
end
function Signal:Connect(f)
	local connection = { Connected = true, f = f }
	function connection:Disconnect()
		self.Connected = false
	end
	table.insert(self.list, connection)
	return connection
end
function Signal:Once(f)
	local connection
	connection = self:Connect(function(...)
		connection:Disconnect()
		f(...)
	end)
	return connection
end
function Signal:Wait()
	local thread = coroutine.running()
	self:Once(function(...)
		resume(thread, ...)
	end)
	return coroutine.yield()
end
function Signal:Fire(...)
	for _, c in table.clone(self.list) do
		if c.Connected then
			task.spawn(c.f, ...)
		end
	end
end

-- Vector3 and Vector2
local Vector3, Vector2 = {}, {}
local data = setmetatable({}, { __mode = "k" })
local v3Methods, v3Meta = {}, {}
local function v3(x, y, z)
	local v
	v = object("Vector3", function(_, k)
		local d = data[v]
		if k == "Magnitude" then
			return math.sqrt(d.X * d.X + d.Y * d.Y + d.Z * d.Z)
		elseif k == "Unit" then
			return v / v.Magnitude
		end
		return d[k] or v3Methods[k] or error(`{tostring(k)} is not a valid member of Vector3`, 2)
	end, v3Meta)
	data[v] = { X = x or 0, Y = y or 0, Z = z or 0 }
	return v
end
local function parts(v)
	if type(v) == "number" then
		return v, v, v
	end
	return v.X, v.Y, v.Z
end
local function operator(f)
	return function(a, b)
		local ax, ay, az = parts(a)
		local bx, by, bz = parts(b)
		return v3(f(ax, bx), f(ay, by), f(az, bz))
	end
end
v3Meta.__add = operator(function(a, b) return a + b end)
v3Meta.__sub = operator(function(a, b) return a - b end)
v3Meta.__mul = operator(function(a, b) return a * b end)
v3Meta.__div = operator(function(a, b) return a / b end)
v3Meta.__unm = function(v) return v3(-v.X, -v.Y, -v.Z) end
v3Meta.__eq = function(a, b) return a.X == b.X and a.Y == b.Y and a.Z == b.Z end
v3Meta.__tostring = function(v) return `{v.X}, {v.Y}, {v.Z}` end
function v3Methods:Dot(b) return self.X * b.X + self.Y * b.Y + self.Z * b.Z end
function v3Methods:Cross(b)
	return v3(self.Y * b.Z - self.Z * b.Y, self.Z * b.X - self.X * b.Z, self.X * b.Y - self.Y * b.X)
end
function v3Methods:Lerp(b, t) return self + (b - self) * t end
Vector3.new = v3
Vector3.zero, Vector3.one = v3(), v3(1, 1, 1)
Vector3.xAxis, Vector3.yAxis, Vector3.zAxis = v3(1, 0, 0), v3(0, 1, 0), v3(0, 0, 1)

local function record(typeName, fields, text)
	return object(typeName, fields, { __tostring = function() return text end })
end
function Vector2.new(x, y)
	x, y = x or 0, y or 0
	return record("Vector2", { X = x, Y = y, Magnitude = math.sqrt(x * x + y * y) }, `{x}, {y}`)
end

-- CFrame: position only, rotation is not supported
local CFrame = {}
function CFrame.new(x, y, z)
	local p = if typeof(x) == "Vector3" then x else v3(x, y, z)
	return object("CFrame", { Position = p, X = p.X, Y = p.Y, Z = p.Z }, {
		__tostring = function() return tostring(p) end,
		__add = function(_, v) return CFrame.new(p + v) end,
		__sub = function(_, v) return CFrame.new(p - v) end,
		__mul = function(_, v)
			return if typeof(v) == "Vector3" then p + v else CFrame.new(p + v.Position)
		end,
	})
end

local Color3 = {}
function Color3.new(r, g, b)
	r, g, b = r or 0, g or 0, b or 0
	return record("Color3", { R = r, G = g, B = b }, `{r}, {g}, {b}`)
end
function Color3.fromRGB(r, g, b)
	return Color3.new((r or 0) / 255, (g or 0) / 255, (b or 0) / 255)
end
local BrickColor = {}
function BrickColor.new(name)
	return record("BrickColor", { Name = name }, name)
end
local UDim, UDim2 = {}, {}
function UDim.new(scale, offset)
	return record("UDim", { Scale = scale or 0, Offset = offset or 0 }, `{scale or 0}, {offset or 0}`)
end
function UDim2.new(xs, xo, ys, yo)
	local x, y = UDim.new(xs, xo), UDim.new(ys, yo)
	return record("UDim2", { X = x, Y = y }, `\{{x}}, \{{y}}`)
end
function UDim2.fromScale(x, y) return UDim2.new(x, 0, y, 0) end
function UDim2.fromOffset(x, y) return UDim2.new(0, x, 0, y) end

-- Enum: any name is accepted
local function cached(make)
	return setmetatable({}, { __index = function(t, k)
		local value = make(k)
		rawset(t, k, value)
		return value
	end })
end
local Enum = cached(function(group)
	return cached(function(name)
		return record("EnumItem", { Name = name }, `Enum.{group}.{name}`)
	end)
end)

-- Instances
local info = setmetatable({}, { __mode = "k" })
local methods = {}
local parentsOf = {
	Part = "BasePart", MeshPart = "BasePart", SpawnLocation = "Part", BasePart = "PVInstance", Model = "PVInstance",
	ModuleScript = "LuaSourceContainer", Script = "LuaSourceContainer", LocalScript = "Script",
	TextLabel = "GuiObject", TextButton = "GuiObject", Frame = "GuiObject",
	IntValue = "ValueBase", StringValue = "ValueBase", BoolValue = "ValueBase", NumberValue = "ValueBase",
}
local function newInstance(className, parent)
	local self = object("Instance", nil, {})
	local state = { props = { Name = className }, children = {}, attributes = {}, signals = {}, className = className }
	info[self] = state
	local p = state.props
	if className == "Part" or className == "MeshPart" or className == "SpawnLocation" then
		p.Position, p.Size, p.Anchored = v3(), v3(4, 1.2, 2), false
		p.CanCollide, p.Transparency, p.Color = true, 0, Color3.fromRGB(163, 162, 165)
	elseif className == "IntValue" or className == "NumberValue" then
		p.Value = 0
	elseif className == "StringValue" then
		p.Value = ""
	elseif className == "BoolValue" then
		p.Value = false
	elseif className == "RemoteEvent" then
		p.OnServerEvent, p.OnClientEvent = newSignal(), newSignal()
	elseif className == "BindableEvent" then
		p.Event = newSignal()
	end
	local m = getmetatable(self)
	m.__tostring = function() return state.props.Name end
	m.__index = function(_, k)
		if k == "ClassName" then
			return className
		elseif k == "Parent" then
			return state.parent
		elseif state.props[k] ~= nil then
			return state.props[k]
		elseif methods[k] then
			return methods[k]
		elseif k == "Touched" or k == "ChildAdded" or k == "ChildRemoved" or k == "Changed" or k == "Destroying"
			or k == "PlayerAdded" or k == "PlayerRemoving" or k == "Heartbeat" or k == "Stepped" then
			state.signals[k] = state.signals[k] or newSignal()
			return state.signals[k]
		end
		local child = methods.FindFirstChild(self, k)
		return child or error(`{tostring(k)} is not a valid member of {className} "{state.props.Name}"`, 2)
	end
	m.__newindex = function(_, k, value)
		if k == "Parent" then
			local old = state.parent
			if old == value then
				return
			end
			if old then
				local siblings = info[old].children
				table.remove(siblings, table.find(siblings, self))
				if info[old].signals.ChildRemoved then info[old].signals.ChildRemoved:Fire(self) end
			end
			state.parent = value
			if value then
				table.insert(info[value].children, self)
				if info[value].signals.ChildAdded then info[value].signals.ChildAdded:Fire(self) end
			end
		else
			if k == "CFrame" then
				state.props.Position = value.Position
			elseif k == "Position" and state.props.Position then
				state.props.CFrame = CFrame.new(value)
			end
			state.props[k] = value
			if state.signals.Changed then state.signals.Changed:Fire(k) end
		end
	end
	if parent then
		self.Parent = parent
	end
	return self
end

function methods:IsA(name)
	local c = info[self].className
	while c do
		if c == name then return true end
		c = parentsOf[c]
	end
	return name == "Instance"
end
function methods:GetChildren() return table.clone(info[self].children) end
function methods:GetDescendants()
	local out = {}
	for _, child in info[self].children do
		table.insert(out, child)
		for _, d in child:GetDescendants() do table.insert(out, d) end
	end
	return out
end
function methods:FindFirstChild(name, recursive)
	for _, child in info[self].children do
		if child.Name == name then return child end
	end
	if recursive then
		for _, d in self:GetDescendants() do
			if d.Name == name then return d end
		end
	end
	return nil
end
function methods:FindFirstChildOfClass(name)
	for _, child in info[self].children do
		if child.ClassName == name then return child end
	end
	return nil
end
function methods:FindFirstChildWhichIsA(name)
	for _, child in info[self].children do
		if child:IsA(name) then return child end
	end
	return nil
end
function methods:WaitForChild(name, timeout)
	local stop = clock + (timeout or 5)
	while clock < stop do
		local child = self:FindFirstChild(name)
		if child then return child end
		task.wait(0.1)
	end
	warn(`Infinite yield possible on WaitForChild("{name}")`)
	return nil
end
function methods:GetFullName()
	local names, current = {}, self
	while current and current.ClassName ~= "DataModel" do
		table.insert(names, 1, current.Name)
		current = current.Parent
	end
	return table.concat(names, ".")
end
function methods:Destroy()
	if info[self].signals.Destroying then info[self].signals.Destroying:Fire() end
	for _, child in self:GetChildren() do child:Destroy() end
	self.Parent = nil
end
function methods:Clone()
	local state = info[self]
	local copy = newInstance(state.className)
	for k, v in state.props do
		if getmetatable(v) ~= Signal then info[copy].props[k] = v end
	end
	info[copy].attributes = table.clone(state.attributes)
	for _, child in state.children do child:Clone().Parent = copy end
	return copy
end
function methods:SetAttribute(k, v) info[self].attributes[k] = v end
function methods:GetAttribute(k) return info[self].attributes[k] end
function methods:GetAttributes() return table.clone(info[self].attributes) end
function methods:FireServer(...) self.OnServerEvent:Fire(nil, ...) end
function methods:FireClient(_, ...) self.OnClientEvent:Fire(...) end
function methods:FireAllClients(...) self.OnClientEvent:Fire(...) end
function methods:Fire(...) self.Event:Fire(...) end

local Instance = { new = newInstance }
local game = newInstance("DataModel")
game.Name = "Game"
local services = {}
function methods:GetService(name)
	if not services[name] then
		services[name] = newInstance(name, game)
		info[game].props[name] = services[name]
	end
	return services[name]
end
for _, name in { "Workspace", "Players", "Lighting", "ReplicatedStorage", "ServerScriptService", "ServerStorage", "StarterGui", "RunService" } do
	game:GetService(name)
end
function methods:GetPlayers() return self:GetChildren() end
function methods:IsServer() return true end
function methods:IsClient() return false end
function methods:IsStudio() return true end
local workspace = services.Workspace

local loaded = {}
local function requireModule(module)
	assert(typeof(module) == "Instance" and module.ClassName == "ModuleScript", "require needs a ModuleScript")
	if loaded[module] == nil then
		local f, err = loadstring(module.Source, "=" .. module.Name)
		if not f then error(err, 2) end
		getfenv(f).script = module
		loaded[module] = f()
	end
	return loaded[module]
end

local globals = getfenv(0)
for name, value in {
	game = game, workspace = workspace, Instance = Instance, Vector3 = Vector3, Vector2 = Vector2,
	CFrame = CFrame, Color3 = Color3, BrickColor = BrickColor, UDim = UDim, UDim2 = UDim2, Enum = Enum,
	task = task, wait = task.wait, spawn = task.defer, delay = task.delay, require = requireModule,
	tick = function() return os.time() + clock end, time = function() return clock end,
	script = newInstance("Script", services.ServerScriptService),
} do
	globals[name] = value
end

-- Run the script, then whatever it scheduled, up to 300 simulated seconds.
return function(main)
	mainThread = coroutine.create(main)
	resume(mainThread)
	local heartbeat = services.RunService.Heartbeat
	while #queue > 0 do
		local best = 1
		for i = 2, #queue do
			local a, b = queue[i], queue[best]
			if a.at < b.at or (a.at == b.at and a.id < b.id) then best = i end
		end
		local item = table.remove(queue, best)
		if item.at > 300 then
			print("(stopped after 300 simulated seconds)")
			break
		end
		local step = item.at - clock
		clock = item.at
		if step > 0 then heartbeat:Fire(step) end
		if coroutine.status(item.thread) == "suspended" then
			if item.args then
				resume(item.thread, table.unpack(item.args, 1, item.args.n))
			else
				resume(item.thread)
			end
		end
	end
end
