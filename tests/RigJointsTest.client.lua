-- Client half of the test: your own avatar, with its animations running.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local RigJoints = require(game:GetService("ReplicatedStorage"):WaitForChild("RigJoints"))

local passed, failed = 0, 0
local function check(name: string, ok: boolean, detail: any?)
	if ok then
		passed += 1
		print("[RigJointsTest] PASS client:", name)
	else
		failed += 1
		warn("[RigJointsTest] FAIL client:", name, detail)
	end
end

local ok, message = pcall(function()
	local player = Players.LocalPlayer
	local character = player.Character or player.CharacterAdded:Wait()
	local humanoid = character:WaitForChild("Humanoid")
	if not player:HasAppearanceLoaded() then
		player.CharacterAppearanceLoaded:Wait()
	end
	task.wait(3)
	print("[RigJointsTest] avatar:", humanoid.RigType, RigJoints.get(character, "Neck") and RigJoints.get(character, "Neck").ClassName)
	if humanoid.RigType ~= Enum.HumanoidRigType.R15 then
		check("avatar is R15", false, "set the avatar type to R15 for this test")
		return
	end
	-- The idle animation moves the head by itself, so we compare every frame with the pose the animation asked for.
	local joint = RigJoints.get(character, "Neck")
	local part0, part1 = RigJoints.parts(joint)
	local function pose(transform: CFrame): CFrame
		if joint:IsA("Motor6D") then
			return joint.C0 * transform * joint.C1:Inverse()
		end
		return joint.Attachment0.CFrame * transform * joint.Attachment1.CFrame:Inverse()
	end
	local function angle(a: CFrame, b: CFrame): number
		local _, turn = (a:Inverse() * b):ToAxisAngle()
		return math.deg(turn)
	end
	local animated: CFrame? = nil
	local offset = CFrame.Angles(0, math.rad(40), 0)
	local stop = RigJoints.offset(character, "Neck", function()
		animated = joint.Transform
		return offset
	end)
	local frames, worst, stacked, jump, slowest = 0, 0, 0, 0, 0
	local last: CFrame? = nil
	for _ = 1, 180 do
		slowest = math.max(slowest, (RunService.PostSimulation:Wait()))
		if animated then
			frames += 1
			local real = part0.CFrame:ToObjectSpace(part1.CFrame)
			worst = math.max(worst, math.abs(angle(pose(animated), real) - 40))
			if last then
				jump = math.max(jump, angle(last, animated))
				-- if the Animator did not reset the joint, this pose is the last one plus our offset
				if angle(offset * last, animated) < 1 then
					stacked += 1
				end
			end
			last = animated
			animated = nil
		end
	end
	check("the offset runs on every frame", frames >= 170, frames)
	check("the head is 40 degrees away from the animation", worst < 1, worst)
	check("the offset does not add up", stacked == 0, stacked)
	print(`[RigJointsTest] client: {frames} frames, slowest {math.round(slowest * 1000)} ms, fastest head move {math.round(jump)} degrees per frame`)
	stop()
	RunService.PostSimulation:Wait()
	worst = 0
	for _ = 1, 60 do
		RunService.PreSimulation:Wait()
		local wanted = pose(joint.Transform)
		RunService.PostSimulation:Wait()
		worst = math.max(worst, angle(wanted, part0.CFrame:ToObjectSpace(part1.CFrame)))
	end
	check("after stop() the head follows the animation again", worst < 1, worst)
end)
check("no errors", ok, message)
while not workspace:GetAttribute("ServerTestDone") do
	task.wait(0.2)
end
task.wait(1)
print(`[RigJointsTest] CLIENT DONE passed={passed} failed={failed}`)
