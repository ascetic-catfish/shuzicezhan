extends RefCounted
class_name Gate3Props
## Small low-poly museum props. Historic scope: corner potted plants.
##
## 展厅装饰削减：本馆六个厅全部是"可摆放展品的展厅"，厅内绿化会与展品争
## 视觉焦点，且每盆都是 pot / rim / soil / trunk / leaves 五组 MultiMesh 加
## 一个 `plant_pot` 碰撞盒。整套 12 盆（corner plants）连同它们的 12 个碰撞
## 盒一并删除 —— 碰撞盒必须同步删除，否则原位置会留下看不见的"空气墙"。
## 类本身和空的 "Gate3Props" 根节点保留：museum_builder.gd 的
## LIGHTMAP_UV_SUBTREES 与烘焙节点路径都还引用这个名字。
##
## Baseboards, door casings and room signs already exist in the venue builder;
## they inherit the new PBR materials and do not need duplicates here.
##
## Gate 8: the Gate 3 wayfinding plates ("参观动线 / 西翼展厅 / 东翼展厅") and
## their `_add_wall_sign` helpers are deleted. The museum keeps only one
## in-world text node, the identity plate built by museum_builder.gd.

var museum: MuseumVenue
var materials: Dictionary
var root: Node3D
var kit


func _init(venue: MuseumVenue, material_library: Dictionary) -> void:
	museum = venue
	materials = material_library
	kit = venue.kit


func build() -> Node3D:
	# 展厅内不再摆放盆栽/绿化：只建空根节点，保持节点路径稳定。
	root = Node3D.new()
	root.name = "Gate3Props"
	museum.add_child(root)
	return root
