extends RefCounted

# Small, platform-independent shop illustrations. Each drawing shares a
# 64-unit view box so details and thumbnails use the same cached texture.
static var cache := {}
const GEAR := {
	"hat_baker": '<path d="M17 37C0 34 6 12 20 16Q31 -3 44 16C60 11 63 34 47 37V54H17Z" fill="#fffdf1"/><path d="M18 44H46M25 32V43M38 32V43"/>',
	"hat_chick": '<path d="M9 45Q6 11 32 12T55 45Z" fill="#ffd85b"/><path d="M8 44H56V52H8Z" fill="#f6a236"/><path d="M25 33L32 29 39 33 32 38Z" fill="#f88539"/><path d="M21 25v2M43 25v2"/>',
	"hat_shades": '<path d="M5 22H26L28 31Q28 46 17 46T5 22M59 22H38L36 31Q36 46 47 46T59 22" fill="#25354b"/><path d="M26 28Q32 23 38 28"/><path d="M14 33L19 28M43 33L48 28" stroke="white"/>',
	"hat_captain": '<path d="M11 35L5 19 31 8 59 19 53 35Z" fill="white"/><path d="M12 35H52V43Q32 59 12 43Z" fill="#243756"/><circle cx="32" cy="24" r="6" fill="#ffce46"/><path d="M16 40H48" stroke="#ffce46"/>',
	"hat_catband": '<path d="M10 46L6 7 26 20M54 46L58 7 38 20" fill="#dc9d79"/><path d="M9 54C5 6 59 6 55 54L48 53C48 16 16 16 16 53Z" fill="#ebbf9f"/>',
	"top_hoodie": '<path d="M18 16Q16 4 32 5T46 16L59 40 49 45 46 38V57H18V38L15 45 5 40Z" fill="#a3bdd0"/><path d="M19 16L32 24 45 16M27 25V34M37 25V34M24 48L27 41H37L40 48Z"/>',
	"top_apron": '<path d="M25 23V14C25 1 39 1 39 14V23"/><path d="M20 20H44L46 34 55 56H9L18 34Z" fill="#dc8a59"/><path d="M18 34H46M25 41H39V49H25Z" fill="#ffe9b2"/>',
	"top_vest": '<path d="M14 9H24L32 26 40 9H50L48 25 55 33V55H9V33L16 25Z" fill="#76bb9b"/><path d="M32 26V55M10 35H54M16 43H25M39 43H48"/>',
	"top_padding": '<path d="M23 7H41L44 14 54 19 60 49 49 52 46 38V57H18V38L15 52 4 49 10 19 20 14Z" fill="#6c8aa9"/><path d="M21 14H43M32 14V56M18 25H46M18 36H46M18 47H46"/>',
	"top_tank": '<path d="M16 8H24Q32 35 40 8H48Q46 25 55 30L49 56H15L9 30Q18 25 16 8Z" fill="#fffdfa"/><path d="M14 36H50M16 44H48" stroke="#4b91af" stroke-width="6"/>',
	"bag_plastic": '<path d="M9 9H21L24 24H40L43 9H55L51 29 56 54Q32 61 8 54L13 29Z" fill="#fffadc"/><path d="M11 37H53M12 45H52" stroke="#dc593a"/>',
	"bag_backpack": '<path d="M23 16Q32 -4 41 16"/><rect x="11" y="13" width="42" height="44" rx="12" fill="#73966a"/><rect x="17" y="33" width="30" height="18" rx="5" fill="#bed49f"/><path d="M18 39H46M27 22H37"/>',
	"bag_costco": '<path d="M20 26V13Q32 -2 44 13V26"/><path d="M6 19H58L53 56H11Z" fill="#6a9ac4"/><path d="M20 19V56M44 19V56" stroke="#fff3d2" stroke-width="5"/>',
	"bag_carrot": '<path d="M8 23H56V54H8Z" fill="#c7935b"/><path d="M8 23L4 9H25L32 23 39 9H60L56 23Z" fill="#ffdaa2"/><path d="M20 33H44V45H20Z" fill="white"/>',
	"bag_lunch": '<path d="M21 21V10H43V21"/><rect x="7" y="18" width="50" height="37" rx="7" fill="#e6745f"/><path d="M8 31H56M26 27H38V37H26Z" fill="#fff1b5"/>',
	"acc_bell": '<circle cx="32" cy="12" r="6"/><circle cx="32" cy="50" r="8" fill="#e78722"/><path d="M10 48Q19 40 17 29C17 8 47 8 47 29Q45 40 54 48Z" fill="#ffcb47"/><path d="M26 25l-2 6" stroke="white"/>',
	"acc_coin": '<circle cx="32" cy="32" r="25" fill="#ffcf56"/><circle cx="32" cy="32" r="19" stroke="#bb7d32"/><path d="M22 23L27 41 32 27 37 41 42 23M20 30H44"/>',
	"acc_cheese": '<path d="M6 31L42 10 58 23V49L6 55Z" fill="#ffb630"/><path d="M6 31L42 10 58 23Z" fill="#ffe570"/><circle cx="23" cy="42" r="4" fill="#df8d1d"/><circle cx="43" cy="35" r="5" fill="#df8d1d"/>',
	"acc_phone": '<rect x="15" y="4" width="34" height="56" rx="6" fill="#536380"/><rect x="19" y="10" width="26" height="41" rx="2" fill="#afdfe2"/><path d="M27 55H37M25 28L36 17M31 34L40 25" stroke="white"/>',
	"acc_clip": '<path d="M15 32L13 47H51L49 32Z" fill="#496984"/><path d="M24 38L20 15C19 0 45 0 44 15L40 38M17 47L14 56M47 47L50 56"/>'
}
const FEATHERS := {"pigeon":"#8299b4","sparrow":"#bc8256","crow":"#414b60","seagull":"#f9f8ee","cat":"#eea462","rat":"#aca39b"}

static func animal(item: Dictionary) -> String:
	var color: String = FEATHERS[item.base]
	var path := ""
	if item.base in ["cat","rat"]:
		if item.base=="cat":
			path = '<path d="M11 36L10 10 25 23H39L54 10 53 36" fill="%s"/>' % color
		else:
			path = '<circle cx="16" cy="22" r="12" fill="#f3b3aa"/><circle cx="48" cy="22" r="12" fill="#f3b3aa"/>'
		path += '<ellipse cx="32" cy="37" rx="23" ry="19" fill="%s"/><path d="M22 32v3M42 32v3M29 40H35L32 43Z"/><path d="M4 40L17 41M47 41L60 40M7 49L17 45M47 45L57 49"/>' % color
	else:
		path = '<path d="M7 55Q8 36 16 20C30 0 57 19 51 35L46 55Z" fill="%s"/><path d="M12 42Q24 31 33 43L25 55H7Z" fill="#e6d6ae"/><circle cx="37" cy="27" r="7" fill="#fff"/><circle cx="39" cy="28" r="2"/><path d="M49 30L61 37 47 39Z" fill="#ffaf42"/>' % color
	if item.tier==4:
		path += '<path d="M18 17L13 4 25 10 32 2 39 10 51 4 46 17Z" fill="#ffe34e"/>'
	elif item.tier>0:
		path += '<path d="M9 52H46" stroke="%s" stroke-width="6"/>' % ("#"+IncData.TIER_COLORS[item.tier].to_html(false))
	return path

static func texture(item: Dictionary) -> Texture2D:
	if item.has("size"):
		return FoodArt.get_texture(item.id)
	if not cache.has(item.id):
		var art: String = animal(item) if item.has("tier") else GEAR[item.id]
		var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="144" height="144" viewBox="0 0 64 64"><g stroke="#29232a" stroke-width="3.5" fill="none" stroke-linecap="round" stroke-linejoin="round">'+art+'</g></svg>'
		var img := Image.new()
		if img.load_svg_from_string(svg) != OK:
			return null
		cache[item.id] = ImageTexture.create_from_image(img)
	return cache[item.id]
