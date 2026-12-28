--!strict
local part = Instance.new("Part")
part.Name = "Box"
part.Position = Vector3.new(1, 2, 3) + Vector3.one
part.Parent = workspace
assert(workspace.Box == part and part:IsA("BasePart") and typeof(part) == "Instance")
assert(typeof(part.Position) == "Vector3" and part.Position == Vector3.new(2, 3, 4))
assert(game:GetService("Workspace") == workspace)
local module = Instance.new("ModuleScript")
module.Source = "return { n = 7 }"
assert((require :: any)(module).n == 7)
local event = Instance.new("BindableEvent")
event.Event:Connect(function(x: string) print("event", x) end)
event:Fire("hi")
task.delay(2, function() print("later", time()) end)
print("waited", task.wait(1), part, part.Position, Enum.KeyCode.E, UDim2.fromScale(1, 1))
print(`full Luau: {#{1, 2, 3}} 😀`)
