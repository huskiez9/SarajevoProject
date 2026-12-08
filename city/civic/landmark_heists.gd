extends RefCounted

enum Room { HOME, MOSQUE, SYNAGOGUE, CHURCH, THEATRE, ARCHIVE }

# The approaches use the playable exterior. Each room is original game fiction.
const JOBS := [
	["Inat kuća", "Engraved copper ewer", [373.3,46.6,-27.1,.1], Room.HOME, "#d0c4ad", "#755242", 9.0],
	["Despića kuća", "Carved walnut miniature", [-169.5,50.8,46.0,PI], Room.HOME, "#c6bba8", "#573c31", 10.0],
	["Svrzina kuća", "Embroidered courtyard panel", [-11.0,74.2,-488.4,PI], Room.HOME, "#cdc6b1", "#61493b", 10.5],
	["Džamija Ferhadija", "Illuminated prayer folio", [-195.0,53.5,-96.3,PI], Room.MOSQUE, "#aaa99c", "#7e786a", 11.0],
	["Aškenaška sinagoga", "Silver Torah pointer", [-361.0,52.11,212.0,0.0], Room.SYNAGOGUE, "#c1b8a7", "#786749", 11.5],
	["Katedrala Srca Isusova", "Gilt altar reliquary", [-321.0,56.4,-117.0,0.0], Room.CHURCH, "#b0aca1", "#8b8071", 12.0],
	["Narodno pozorište Sarajevo", "Enamel stage miniature", [-708.0,50.4,109.0,0.0], Room.THEATRE, "#c4b5a0", "#794748", 12.5],
	["Gazi Husrev-begova džamija", "Pierced brass sanctuary lamp", [-36.0,49.5,-122.0,PI], Room.MOSQUE, "#b5aa93", "#968264", 13.0],
	["Vijećnica", "Municipal seal press", [335.0,51.0,-73.0,.5], Room.ARCHIVE, "#c1ac8f", "#8b6354", 13.5],
	["Predsjedništvo BiH", "Ceremonial inkstand", [-1256.0,49.6,-64.0,0.0], Room.ARCHIVE, "#bab2a1", "#706156", 14.0],
]

static func claim_id(index: int) -> String:
	return "landmark-heist:%02d" % (index + 1)


static func next_job(claimed: Dictionary) -> int:
	for index in JOBS.size():
		if not claimed.has(claim_id(index)):
			return index
	return JOBS.size()
