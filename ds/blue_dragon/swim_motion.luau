-- Positions are in page points. Rates, stroke timing and drag use body
-- lengths and seconds so a resize preserves each fish's swimming gait.
local M = {}
local PI = math.pi
local TAU = 2 * PI

local function clamp(x, low, high)
	return math.max(low, math.min(high, x))
end

local function follow(value, target, rate, dt)
	return value+(target-value)*(1-math.exp(-rate*dt))
end

local function random(f)
	f.seed = f.seed * 16807 % 2147483647
	return f.seed / 2147483647
end

-- Different starting quarters and stroke periods keep the school out of lockstep.
local koi = {
	{length=219, frequency=1.43, x=0.20, y=0.46, heading=-0.38, phase=0, scull=4.1, glide=0.04, scale=0.34},
	{length=169, frequency=1.73, x=0.77, y=0.60, heading=2.82, phase=PI, scull=1.5, glide=0.32, scale=0.27},
	{length=185, frequency=1.57, x=0.29, y=0.76, heading=-0.92, phase=1.81, scull=5.2, glide=0.52, scale=0.27},
	{length=156, frequency=1.84, x=0.72, y=0.25, heading=2.18, phase=4.35, scull=2.8, glide=0.21, scale=0.24},
}

function M.new_school(seed)
	local school = table.create(#koi)
	for index,profile in koi do
		school[index] = {
			seed = math.max(1, math.floor(seed + index * 7919) % 2147483647),
			x = 0, y = 0, vx = 0, vy = 0, heading = profile.heading,
			length = profile.length, frequency = profile.frequency,
			phase = profile.phase, cadence = 1, rate = 0.68,
			scull = profile.scull, effort = 0, tailEffort = 0, fin = 0,
			steer = 0, yaw = 0, bend = 0, tailBend = 0, caution = 0,
			coasting = true, timeLeft = profile.glide, coastAge = 0,
			intensity = 0, tx = 0, ty = 0, goalTime = 0,
		}
	end
	return school
end

local function goal(f, w, h)
	for _ = 1, 6 do
		local bearing = f.heading + (random(f) - 0.5) * 2.30
		local reach = f.length * (1.35 + 2.4 * random(f))
		local x, y = f.x + math.cos(bearing)*reach, f.y + math.sin(bearing)*reach
		local margin = 0.55 * f.length
		if x > margin and x < w-margin and y > margin and y < h-margin then
			f.tx, f.ty, f.goalTime = x, y, 2.3 + 3.0 * random(f)
			return
		end
	end
	f.tx, f.ty = w*(0.26 + 0.48*random(f)), h*(0.26 + 0.48*random(f))
	f.goalTime = 2.6
end

function M.resize(f, oldW, oldH, w, h, index)
	local length = math.min(koi[index].length, math.min(w,h) * koi[index].scale)
	if oldW > 0 and oldH > 0 then
		f.x, f.y = w*f.x/oldW, h*f.y/oldH
		f.tx, f.ty = w*f.tx/oldW, h*f.ty/oldH
		f.vx, f.vy = f.vx*length/f.length, f.vy*length/f.length
	else
		f.x, f.y = w*koi[index].x, h*koi[index].y
		f.vx, f.vy = 0.50*length*math.cos(f.heading), 0.50*length*math.sin(f.heading)
	end
	f.length = length
	if oldW == 0 then goal(f, w, h) end
end

local function bearing(f, school, w, h, dt)
	f.goalTime = f.goalTime - dt
	local dx, dy = f.tx-f.x, f.ty-f.y
	if f.goalTime <= 0 or dx*dx+dy*dy < (0.58*f.length)^2 then
		goal(f, w, h)
		dx, dy = f.tx-f.x, f.ty-f.y
	end
	local distance = math.max(1, math.sqrt(dx*dx+dy*dy))
	dx, dy = dx/distance, dy/distance
	local c, s = math.cos(f.heading), math.sin(f.heading)
	f.caution = 0
	-- Numeric slots remember the passing side for each neighbour. They copy
	-- with the predicted pose when the next stretch of animation is prepared.
	for other, peer in school do
		if f == peer then continue end
		local rx, ry = peer.x-f.x, peer.y-f.y
		local vx, vy = peer.vx-f.vx, peer.vy-f.vy
		local ahead = clamp(-(rx*vx+ry*vy) / math.max(1,vx*vx+vy*vy), 0, 2.0)
		local ax, ay = rx+ahead*vx, ry+ahead*vy
		local gap = math.max(1, math.sqrt(ax*ax+ay*ay))
		local room = 0.70*(f.length+peer.length)
		local present = math.max(1,math.sqrt(rx*rx+ry*ry))
		local near = clamp(1-present/room,0,1)
		local conflict = clamp(1-gap/room,0,1)
		if conflict > 0 then
			if f[other] == nil then f[other] = c*ay-s*ax > 0.12*f.length and -1 or 1 end
			-- A fish about to cross another yields before their noses meet.
			-- At close range the current separation outweighs the prediction.
			local repel = 2.95*conflict
			dx = dx-repel*(ax/gap+s*f[other])-3.5*near*rx/present
			dy = dy-repel*(ay/gap-c*f[other])-3.5*near*ry/present
		else
			f[other] = nil
		end
		local closing = clamp((c*rx+s*ry)/present,0,1)
		f.caution = math.max(f.caution,near,conflict*closing)
	end

	-- Look past the nose. Give the wall the deciding vote when it is close.
	local nx, ny = f.x+1.27*f.vx+0.48*f.length*c, f.y+1.27*f.vy+0.48*f.length*s
	local margin = 0.95*f.length
	local wallX = math.max(0,1-nx/margin)-math.max(0,1-(w-nx)/margin)
	local wallY = math.max(0,1-ny/margin)-math.max(0,1-(h-ny)/margin)
	dx, dy = dx+5.1*wallX, dy+5.1*wallY
	f.caution = math.max(f.caution, clamp(-c*wallX-s*wallY,0,1))
	return math.atan2(c*dy-s*dx, c*dx+s*dy)
end

local function gait(f, error, dt)
	f.timeLeft = f.timeLeft-dt
	if f.coasting then
		f.coastAge = f.coastAge+dt
		if f.timeLeft > 0 and (f.coastAge < 0.25 or math.abs(error) < 1.12) then return end
		local draw = random(f)
		local strokes = draw < 0.29 and 1 or (draw < 0.65 and 2 or (draw < 0.9 and 3 or 4))
		f.cadence = f.frequency*(0.82+0.33*random(f))
		f.intensity = 0.71+0.34*random(f)
		f.timeLeft = (0.11+0.5*strokes)/f.cadence
		f.coasting = false
	elseif f.timeLeft <= 0 then
		f.coasting = true
		f.coastAge = 0
		f.timeLeft = (0.52+0.78*random(f))*(1.52/f.frequency)
	end
end

local function propel(f, dt, thrust, drag)
	local c, s = math.cos(f.heading), math.sin(f.heading)
	local forward = (f.vx*c+f.vy*s)/f.length
	local side = (-f.vx*s+f.vy*c)/f.length * math.exp(-8*dt)
	forward = math.max(0, forward + (thrust - drag*forward*forward - 0.12*forward)*dt)
	local vx, vy = (forward*c-side*s)*f.length, (forward*s+side*c)*f.length
	f.x, f.y = f.x+0.5*(f.vx+vx)*dt, f.y+0.5*(f.vy+vy)*dt
	f.vx, f.vy = vx, vy
end

local function swim(f, error, dt)
	gait(f,error,dt)
	local drive = f.coasting and 0 or f.intensity
	-- The last wave still travels to the peduncle after the muscles at the
	-- shoulder relax. Keep advancing phase as its amplitude dies away.
	f.effort = follow(f.effort,drive,f.coasting and 8.5 or 10.5,dt)
	f.tailEffort = follow(f.tailEffort,f.effort,f.coasting and 6.7 or 8.5,dt)
	local cadence = f.coasting and 0.56 or f.cadence
	f.rate = follow(f.rate,cadence,f.coasting and 3.8 or 7.0,dt)
	f.phase = f.phase+TAU*f.rate*dt

	-- The centre of mass follows an arc. Maintain one turn through several
	-- strokes; near an about-face keep the chosen side around the angle wrap.
	if math.abs(error) > 2.45 and error*f.steer < 0 and math.abs(f.steer) > 0.36 then
		error = -error
	end
	local speed = math.sqrt(f.vx*f.vx+f.vy*f.vy)/f.length
	local limit = 1.75+0.85*f.caution
	local request = clamp(1.75*error,-limit,limit)
	f.steer = follow(f.steer,request,3.5+2.5*f.caution,dt)
	local purchase = 0.54+0.63*f.tailEffort+0.25*f.caution
	local wantYaw = f.steer*(speed+0.35*f.caution)*purchase
	f.yaw = follow(f.yaw,wantYaw,5.0,dt)
	f.heading = f.heading+f.yaw*dt

	-- Curvature reaches the shoulder first. The aft body loads later and
	-- can still be unwinding while the head is starting the opposite turn.
	local curve = f.steer*(0.47+0.34*f.effort+0.15*f.caution)
	f.bend = follow(f.bend,curve,6.5,dt)
	f.tailBend = follow(f.tailBend,1.24*f.bend+0.16*f.yaw,3.7,dt)
	local finTarget = 0.09+0.24*f.effort+0.22*math.abs(f.steer)+0.24*f.caution
	f.fin = follow(f.fin,finTarget,4.2,dt)
	f.scull = f.scull+TAU*(0.40+0.30*f.effort+0.20*f.caution)*dt

	local sweep = math.cos(f.phase)
	local thrust = (0.70+2.35*sweep*sweep)*f.effort*f.tailEffort / (1+0.23*math.abs(f.steer))
	propel(f,dt,thrust*(1-0.64*f.caution),0.44+0.84*f.effort+2.2*f.caution)
end

function M.step_school(school, w, h, dt)
	-- Everyone sees the same positions and velocities before anyone advances.
	for _, f in school do f.nextTurn = bearing(f,school,w,h,dt) end
	for _, f in school do swim(f,f.nextTurn,dt) end
end

return M
