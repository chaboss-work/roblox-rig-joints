--!strict
--[[
	RigJoints: one small API for both kinds of R15 avatar joints.

	On 18 February 2027 Roblox turns on the Avatar Joint Upgrade for every R15 game. Avatars then have
	AnimationConstraint joints instead of Motor6D, and code that writes C0 or looks for Motor6D stops working.
	This module works with both, so you can switch now and stay safe on the day.

		local RigJoints = require(game.ReplicatedStorage.RigJoints)

		-- turn the head, on top of the running animation (LocalScript)
		local stop = RigJoints.offset(character, "Neck", function(dt)
			return CFrame.Angles(0, math.rad(40), 0)
		end)
		stop()                                    -- back to normal

		-- ragdoll (server Script)
		RigJoints.setRagdoll(character, true)
		RigJoints.setRagdoll(character, false)

	MIT license. https://github.com/chaboss-work/roblox-rig-joints
]]

local RunService = game:GetService("RunService")

local RigJoints = {}

export type Joint = AnimationConstraint | Motor6D

local function isJoint(item: Instance): boolean
	return item:IsA("AnimationConstraint") or item:IsA("Motor6D")
end

-- The body joint with this name: "Neck", "Waist", "RightShoulder", ... nil if the rig has none.
function RigJoints.get(character: Model, name: string): Joint?
	local old: Joint? = nil
	for _, item in character:GetDescendants() do
		if item.Name == name then
			if item:IsA("AnimationConstraint") then
				return item
			elseif item:IsA("Motor6D") then
				old = item
			end
		end
	end
	return old
end

-- Every body joint of the character, as { [name] = joint }. Tools and accessories are skipped.
function RigJoints.all(character: Model): { [string]: Joint }
	local joints: { [string]: Joint } = {}
	for _, part in character:GetChildren() do
		if part:IsA("BasePart") then
			for _, item in part:GetChildren() do
				if isJoint(item) and not (joints[item.Name] and item:IsA("Motor6D")) then
					joints[item.Name] = item :: any
				end
			end
		end
	end
	return joints
end

-- The two parts a joint connects.
function RigJoints.parts(joint: Joint): (BasePart?, BasePart?)
	if joint:IsA("Motor6D") then
		return joint.Part0, joint.Part1
	end
	local a, b = (joint :: AnimationConstraint).Attachment0, (joint :: AnimationConstraint).Attachment1
	return a and a.Parent :: any, b and b.Parent :: any
end

-- Adds a rotation or movement to a joint on every frame, on top of the animation. Call it on the client.
-- `compute` gets the frame time and returns a CFrame, or nil for "no change this frame".
-- Returns a function that stops it. It also stops by itself when the character is removed.
function RigJoints.offset(character: Model, name: string, compute: (number) -> CFrame?): () -> ()
	local joint = RigJoints.get(character, name)
	local animator = character:FindFirstChildWhichIsA("Animator", true)
	local connection: RBXScriptConnection
	-- Between PreAnimation and PreSimulation the Animator writes Transform, so our change goes after it.
	connection = RunService.PreSimulation:Connect(function(dt)
		if not character:IsDescendantOf(workspace) then
			connection:Disconnect()
			return
		end
		if not joint or not joint.Parent then
			joint = RigJoints.get(character, name) -- the avatar was rebuilt, for example by ApplyDescription
			if not joint then
				return
			end
		end
		if animator and animator.EvaluationThrottled then
			return -- the Animator skipped this frame, so Transform still has our change
		end
		local change = compute(dt)
		if change then
			joint.Transform = change * joint.Transform
		end
	end)
	return function()
		connection:Disconnect()
	end
end

local RAGDOLL_TAG = "RigJointsRagdoll"

-- Lets the body fall as a ragdoll, or puts it back. Call it on the server.
function RigJoints.setRagdoll(character: Model, on: boolean)
	local humanoid = character:FindFirstChildWhichIsA("Humanoid")
	for name, joint in RigJoints.all(character) do
		if name ~= "Root" then -- keep the body attached to HumanoidRootPart
			local part0, part1 = RigJoints.parts(joint)
			if on and part0 and part1 and not part1:FindFirstChild(RAGDOLL_TAG .. name) then
				local needsSocket = true
				for _, item in part1:GetChildren() do
					if item:IsA("BallSocketConstraint") then
						needsSocket = false -- upgraded avatars already have one next to every joint
					end
				end
				if needsSocket and joint:IsA("Motor6D") then
					local folder = Instance.new("Folder")
					folder.Name = RAGDOLL_TAG .. name
					local a, b = Instance.new("Attachment"), Instance.new("Attachment")
					a.Name, b.Name = folder.Name .. "A", folder.Name .. "B"
					a.CFrame, b.CFrame = joint.C0, joint.C1
					a.Parent, b.Parent = part0, part1
					local socket = Instance.new("BallSocketConstraint")
					socket.Attachment0, socket.Attachment1 = a, b
					socket.LimitsEnabled, socket.TwistLimitsEnabled = true, true
					socket.UpperAngle = 60
					socket.Parent = folder
					local noCollision = Instance.new("NoCollisionConstraint")
					noCollision.Part0, noCollision.Part1 = part0, part1
					noCollision.Parent = folder
					folder.Parent = part1
				end
			end
			joint.Enabled = not on
			if not on and part0 and part1 then
				local tag = RAGDOLL_TAG .. name
				for _, item in { part1:FindFirstChild(tag), part1:FindFirstChild(tag .. "B"), part0:FindFirstChild(tag .. "A") } do
					item:Destroy()
				end
			end
		end
	end
	if humanoid then
		humanoid.AutoRotate = not on
		humanoid.PlatformStand = on
		if not on and humanoid.Health > 0 then
			humanoid:ChangeState(Enum.HumanoidStateType.GettingUp) -- without this a body can stay on the ground
		end
	end
end

return RigJoints
