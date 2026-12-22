-- Put this into ServerScriptService and press Play. It prints PASS or FAIL for every case.
local Players = game:GetService("Players")
local RigJoints = require(game:GetService("ReplicatedStorage"):WaitForChild("RigJoints"))

local passed, failed = 0, 0
local function check(name: string, ok: boolean, detail: any?)
	if ok then
		passed += 1
		print("[RigJointsTest] PASS", name)
	else
		failed += 1
		warn("[RigJointsTest] FAIL", name, detail)
	end
end

local function run()
	local rig = Players:CreateHumanoidModelFromDescriptionAsync(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
	rig:PivotTo(CFrame.new(0, 6, 20))
	rig.Parent = workspace
	task.wait(1)

	local neck = RigJoints.get(rig, "Neck")
	print("[RigJointsTest] joint class:", neck and neck.ClassName)
	check("finds the neck", neck ~= nil)
	check("unknown joint is nil", RigJoints.get(rig, "Tail") == nil)
	local count = 0
	for _ in RigJoints.all(rig) do
		count += 1
	end
	check("15 joints", count == 15, count)
	local part0, part1 = RigJoints.parts(neck)
	check("parts of the neck", part0 == rig.UpperTorso and part1 == rig.Head)

	if neck:IsA("AnimationConstraint") then
		local ok = pcall(function()
			(neck :: any).C0 = CFrame.new()
		end)
		check("writing C0 fails on the new joint", not ok)
	end

	-- offset
	local function headYaw(): number
		local _, y = rig.UpperTorso.CFrame:ToObjectSpace(rig.Head.CFrame):ToEulerAnglesYXZ()
		return math.deg(y)
	end
	local before = headYaw()
	local target = CFrame.Angles(0, math.rad(40), 0)
	local first = true
	local stop = RigJoints.offset(rig, "Neck", function()
		if rig:FindFirstChildWhichIsA("Animator", true) and #rig:FindFirstChildWhichIsA("Animator", true):GetPlayingAnimationTracks() > 0 then
			return target
		end
		if first then -- nothing resets Transform on a rig without a running animation
			first = false
			return target
		end
		return nil
	end)
	task.wait(0.5)
	local during = headYaw()
	stop()
	check("head turned by 40 degrees", math.abs(during - before - 40) < 2, `{before} -> {during}`)

	-- ragdoll: fall and stand up four times, pushed in a different direction each time
	local high = rig.Head.Position.Y
	local fell, attached, stood = 0, 0, 0
	local heights = {}
	for round, push in { Vector3.new(0, 0, 0), Vector3.new(40, 10, 0), Vector3.new(-30, 20, 30), Vector3.new(0, 30, -40) } do
		RigJoints.setRagdoll(rig, true)
		RigJoints.setRagdoll(rig, true) -- twice must not break anything
		rig.UpperTorso:ApplyImpulse(push * rig.UpperTorso.AssemblyMass)
		task.wait(2.5)
		local low = rig.Head.Position.Y
		if low < high - 1.5 then
			fell += 1
		end
		local neckGap = (rig.Head.Position - rig.UpperTorso.Position).Magnitude
		local handGap = (rig.LeftHand.Position - rig.LeftLowerArm.Position).Magnitude
		if neckGap < 3 and handGap < 2 then
			attached += 1
		end
		RigJoints.setRagdoll(rig, false)
		task.wait(3)
		if math.abs(rig.Head.Position.Y - high) < 0.5 and rig.UpperTorso.CFrame.UpVector.Y > 0.9 then
			stood += 1
		end
		table.insert(heights, string.format("%.1f/%.1f", low, rig.Head.Position.Y))
	end
	print("[RigJointsTest] head height down/up:", table.concat(heights, " "), "standing:", string.format("%.1f", high))
	check("the body falls, 4 of 4", fell == 4, fell)
	check("head and hand stay attached, 4 of 4", attached == 4, attached)
	check("the body stands again, 4 of 4", stood == 4, stood)
	local leftovers = 0
	for _, item in rig:GetDescendants() do
		if string.find(item.Name, "RigJointsRagdoll", 1, true) then
			leftovers += 1
		end
	end
	check("nothing is left behind", leftovers == 0, leftovers)
	rig:Destroy()
end

local ok, message = pcall(run)
check("no errors", ok, message)
print(`[RigJointsTest] SERVER passed={passed} failed={failed}`)
workspace:SetAttribute("ServerTestDone", true)
