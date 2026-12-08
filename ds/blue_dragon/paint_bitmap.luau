--!strict
-- Shader inputs take a Bitmap. Draw each local atlas at its native size
-- once, then hold the decoded bitmap across chat and palette changes.
type Asset = { path: string, alpha: string?, width: number, height: number }
return function(open: () -> any): () -> any
	local cache: State<any>? = nil
	local asset: Asset? = nil
	local loading = false
	return function(): any
		if not cache then
			local sheet = open()
			local source: Asset = sheet.encoded or sheet
			asset = source
			cache = ui.state("blue_dragon.texture." .. source.path, nil :: any)
		end
		local state, source = cache :: State<any>, asset :: Asset
		local image = state:get()
		if image or loading then return image end
		loading = true
		local function failed(reason)
			warn("Blue Sea Dragon could not load " .. source.path .. ": " .. tostring(reason))
			loading = false
		end
		local w, h = source.width, source.height
		ui.render_canvas(function(c)
			c:image(source.path, 0, 0, w, h)
			if source.alpha then c:image(source.alpha, 0, h, w, h) end
		end, { width = w, height = if source.alpha then 2*h else h, scale = 1 }):after(function(png)
			ui.decode_image(png):after(function(bitmap) state:set(bitmap) end, failed)
		end, failed)
		return nil
	end
end
