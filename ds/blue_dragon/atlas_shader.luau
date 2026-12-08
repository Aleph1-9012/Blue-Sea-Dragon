--!strict
-- A native canvas composites translucent pixels. Store unassociated RGB
-- and coverage on two opaque planes to retain the ink in fine edges.
return function(name: string)
	local sampler = "zgx_" .. name
	local helpers = [[
fn blue_atlas_size() -> vec2<f32> {
    return SAMPLER_size()*vec2<f32>(1.0,0.5);
}
fn blue_atlas(uv: vec2<f32>) -> vec4<f32> {
    let edge = 0.5/blue_atlas_size().y;
    let p = vec2<f32>(uv.x,0.5*clamp(uv.y,edge,1.0-edge));
    return vec4<f32>(SAMPLER(p).rgb,SAMPLER(p+vec2<f32>(0.0,0.5)).r);
}
]]
	helpers = string.gsub(helpers, "SAMPLER", sampler)
	return function(source: string, options): any
		if options.images and options.images[name] then
			source = string.gsub(source, sampler .. "_size%(", "blue_atlas_size(")
			source = string.gsub(source, sampler .. "%(", "blue_atlas(")
			source = helpers .. source
		end
		return ui.layer_shader(source, options)
	end
end
