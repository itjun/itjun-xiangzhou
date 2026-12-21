extends "res://ui/expedition/arena.gd"

const Progress := Run.Progress
const Indoor := Run.Indoor
const Journey := Progress.Journey
const RISK := {"elite":"精英战","tower":"守塔","road":"普通战","house":"进屋","boss":"首领战"}
const ERRANDS := {"paper":"打扫","house":"进屋","wash":"洗手","gear":"收集","chime":"合奏",
	"wood":"搬运","care":"分工","rail":"修桥","cross":"陪伴","shore":"清理","wheel":"疏通",
	"paint":"配色","park":"亮灯","key":"接钥匙","wind":"送电","water":"送电","bell":"送电","power":"通车"}
const REWARD := {"basic":"学一项本领","gift":"挑一件遗物","elite":"精英的遗物","forge":"改造武器","survive":"生存塔的奖励","attack":"攻击塔的奖励","summon":"征服塔的奖励"}
const RARITY := {"普通":Color("52705b"),"稀有":Color("2b638c"),"史诗":Color("765397"),"传说":Color("a55321")}
# 选择时先讲用途。精确的数值留在手册中。
const SIMPLE := {
	"跳火":"一道闪电能再传给一只泥怪","雷步":"闪开时给身边的泥怪挂雷印","追雷":"大招最后再落一道雷",
	"碎晶":"打碎冰块，冰片飞向两边","冰径":"闪开时留一条减速的冰路","雪垒":"放完大招，得到冰盾",
	"余烬":"火球打中后，还能继续烧","火线":"闪开时留一条火线","花开":"大招让火种再炸一次",
	"回风":"把泥怪推到墙边，多打一下","风幕":"闪开后能挡一次飞来的攻击","合流":"大招先把泥怪聚到一起",
	"厚衣":"能多挨几下，马上补血","轻鞋":"跑得更快","藤甲":"每场第一次挨打少掉血",
	"护膝":"闪开后再挨打，少掉一些血","药囊":"吃苹果和糯米饭多补些血","稳步":"站得稳，不容易被推远",
	"磨刃":"每次普攻打得更重","快手":"出手更快","长柄":"站得远一点也能打中",
	"集中":"先打中的那只，伤害更高","扩散":"每打三下，也打到旁边的怪"
}
var street := preload("res://ui/expedition/street_art.gd").new()
var task_guide := preload("res://ui/expedition/task_guide.gd").new()
var stack: Array = []
var overlay := ""
var slots: Array = []
var cursor := 0
var hover := ""
var is_pad := false
var is_stored := false
var is_bad := false
var card_cursor := 0
var is_family := true
var is_series := false
var chosen := 0
var story := 0
var seed_text := ""
var saved := {}
var save_path := Progress.SLOT
var best_path := Progress.RECORDS
var error := ""
var notification := ""
var notice_left := 0.0
var guide_line := ""
var is_saved := false
var since := 0.0

func screen() -> String:
	return overlay if overlay!="" else (run.phase if run else "")

func key(k: String, pad: String) -> String:
	return pad if is_pad else k

func hit(pt: Vector2) -> String:
	for j in range(slots.size()-1,-1,-1):
		if slots[j].rect.has_point(pt):
			return slots[j].id
	return ""

func selected() -> String:
	return "" if slots.is_empty() else slots[clampi(cursor,0,slots.size()-1)].id

func active(id: String, rect: Rect2) -> bool:
	var hot: bool=id==hover or (hover=="" and cursor==slots.size() and screen() not in ["walk","fight","inside","arrival"])
	slots.append({"rect":rect,"id":id})
	return hot

func button(id: String, label: String, rect: Rect2, primary := false, size := 21) -> void:
	var hot := active(id,rect)
	var fill := GOLD if hot else (Color("2a7157") if primary else Color("183b38f5"))
	box(rect,fill,12,GOLD if primary or hot else Color("93a890"),1.8)
	text(label,rect.get_center().x,rect.get_center().y+size*0.36,size,INK if hot else PAPER)

func paragraph(line: String, center: Vector2, width: float, size: int, color: Color, centered := true) -> void:
	var part := ""
	var lines := []
	for c in line:
		if c=="\n" or art.width(part+c,size)>width:
			lines.append(part)
			part=""
		if c!="\n":
			part+=c
	lines.append(part)
	for i in lines.size():
		text(lines[i],center.x,center.y+(size+7)*i,size,color,centered)

static func clock(seconds: float) -> String:
	return "%02d:%02d"%[int(seconds)/60,int(seconds)%60]

func _draw() -> void:
	slots.clear()
	if not visible:
		return
	var mode := screen()
	if not run:
		plate([1,5,8,9,11][story])
	if mode not in ["walk","fight","inside","arrival"]:
		draw_rect(SCREEN,Color("102d2b9c"))
	match mode:
		"setup": _setup()
		"confirm":
			var prompt := "会替换上一次主线进度。单章进度保留。" if is_series else "会替换上一次单章进度。主线进度保留。"
			if is_series and saved.get("version")==Progress.WALK_VERSION:
				prompt="会替换旧版冒险进度。想接着玩旧版，请回首页选继续冒险。"
			_dialog("重新出发？",prompt,["返回","开始新一局"],["back","replace"])
		"inside","walk","fight","arrival": _playing()
		"house":
			_dialog(C.HOUSES[run.room_id][0],Indoor.details(run.plan,run.room_id),run.options)
		"swap":
			var what := "遗物已满" if run.previous=="draft" else "口袋里已经有东西了"
			var detail: String="换下哪件遗物？新拿到的是"+run.swap_item+"。" if run.previous=="draft" else Kit.NOTES[run.swap_item]
			_dialog(what,detail,run.options)
		"pause": _pause()
		"journal": _journal()
		"ledger": _ledger()
		"map": _map()
		"manual": _manual()
		"won","lost": _result()
		"save_error": _dialog("进度还没存好","请检查可用空间，再试一次。",["重试保存","返回"],["save_again","back"])
	if mode not in ["inside","walk","fight","arrival"]:
		text(key("方向键选择　回车确认　Esc 返回","十字键选择　A 确认　B 返回"),672,731,18,PAPER,true,4)
	if error!="":
		tag(error,Vector2(672,694),Color("933929"),PAPER,19)
	elif notice_left>0:
		tag(notification,Vector2(672,692),SHADE,GOLD,18)

func _setup() -> void:
	var info: Dictionary=C.HEROES[chosen]
	var weapon: String=Kit.WEAPONS[chosen*2]
	box(Rect2(128,57,1088,636),SHADE,24,EDGE,2)
	text(Run.Tale.TITLE if is_series else Run.Tale.TITLES[story],672,122,41,GOLD)
	text(Run.Tale.OPENING if is_series else Run.Tale.GOALS[story],672,166,22,PAPER)
	button("start","去镇上",Rect2(490,524,364,62),true,26)
	box(Rect2(196,194,950,180),PAPER,17)
	icon(chosen*2,Vector2(287,284),137)
	text(info.name+"　"+weapon+"　自动普攻",387,249,27,INK,false)
	text(Kit.NOTES[weapon],387,292,20,INK,false)
	text(key("按一次 K","按一次 Y")+" 释放"+info.skill+"　冷却 "+str(Plan.COOLDOWNS[chosen])+" 秒",387,337,21,Color("906124"),false)
	button("mode","亲子模式" if is_family else "标准模式",Rect2(196,405,218,55))
	text("首领血量更低，战后回 15 血，倒下可在原地满血重试。" if is_family else "战后回 6 血，倒下后从本篇第一站重新出发。",443,440,20,PAPER,false)
	button("manual","怎么玩",Rect2(196,532,145,47))
	button("back","换故事",Rect2(996,532,145,47))
	if is_stored:
		text("出发前会请你确认是否替换存档",672,676,17,GOLD)

func _progress(y: float) -> void:
	var total: int=Plan.LENGTH[run.story]
	var left := 672-(total-1)*44
	draw_line(Vector2(left,y),Vector2(left+(total-1)*88,y),EDGE,2)
	for i in total:
		var pos := Vector2(left+i*88,y)
		var current: bool=i+1==run.stage
		draw_circle(pos,22 if current else 16,GOLD if current else (Color("367253") if i+1<run.stage else INK))
		text(str(i+1),pos.x,y+6,18,INK if current else PAPER)

func _card_image(name_key: String, pos: Vector2) -> void:
	var pool := Kit.RELICS.slice(0,7)+Kit.DEFENSE+Kit.OFFENSE
	if name_key in Kit.RESERVE:
		item([14,1,3][Kit.RESERVE.find(name_key)],pos,97)
	elif name_key in pool:
		keepsake(pool.find(name_key),pos,100)
	elif "+" in name_key:
		var parts := name_key.split("+")
		keepsake(pool.find(parts[0]),pos-Vector2(36,0),75)
		keepsake(pool.find(parts[1]),pos+Vector2(36,0),75)
	elif name_key in Kit.SUPPLIES:
		icon(Kit.SUPPLIES.find(name_key)+8,pos,97)
	elif name_key in Kit.FORGE:
		icon(run.kit.weapon,pos,106)
		if name_key=="扩散":
			icon(run.kit.weapon,pos-Vector2(53,9),43,-0.5)
			icon(run.kit.weapon,pos+Vector2(53,-9),43,0.5)
	elif name_key in Kit.SKILLS[run.kit.hero_id]:
		var skill: int=Kit.SKILLS[run.kit.hero_id].find(name_key)
		if skill==1:
			keepsake(8,pos,96)
			icon(run.kit.hero_id*2,pos+Vector2(42,-30),46)
		else:
			icon(run.kit.hero_id*2 if skill==2 else run.kit.weapon,pos,101)
	elif name_key in Kit.SPIRITS:
		helper(Kit.SPIRITS.find(name_key),pos+Vector2(0,51),105)
	else:
		keepsake(9,pos,95)

func _reward_height() -> float:
	return 107.0+maxi(0,run.card_sets[0].size()-1)*51

func _rewards() -> void:
	# 收好货物后再把选项从底边抬起。脚下的路、人物和移动输入一直保留。
	var delay := 3.6-run.scene_time
	if delay<0.76:
		return
	var count := run.card_sets.size()
	if run.prize=="replace":
		tag("拿到"+run.replacement+"，想换下哪一件？",Vector2(672,585))
		for i in count:
			button("pick"+str(i),str(i+1)+"  "+run.card_sets[i][0],Rect2(50+i*208,625,194,58),i==card_cursor,19)
		return
	# 兼容旧进度里尚未领走的多行奖励。
	var height := _reward_height()
	var top := 737-height+(1.0-smoothstep(0.76,1.08,delay))*(height+70)
	var what := "挑一份带上"
	if run.is_forging():
		what="给"+Kit.WEAPONS[run.kit.weapon]+"选个打法"
	elif run.prize=="relic":
		what="挑一件遗物"
	elif run.draft_at==2:
		what="第三段送你本领、武器改造和遗物"
	elif run.tale:
		what="选一个喜欢的本领"
	if run.tale and run.card_sets[0].size()==1:
		what+=key("　左右选，回车确定","　十字键选，A 确定")
	tag(what,Vector2(672,top-24),SHADE,GOLD,19)
	if run.prize=="skill" and not run.kit.is_rerolled or run.draft_at>=0 and not run.is_forging() and not run.kit.is_rerolled and (run.history[run.draft_at].path!="elite" or run.draft_at<Plan.LAST_DRAFT[run.story]):
		button("reroll",key("Q 换一批","左摇杆 换一批"),Rect2(1090,top-49,192,40),false,18)
	for i in count:
		var group: Array=run.card_sets[i]
		var rect := Rect2(672+(i-count*0.5)*422+6,top,410,height)
		var p := rect.position
		var focus := active("pick"+str(i),rect) or hover=="" and card_cursor==i
		box(rect,Color("fff3d6fd") if focus else Color("103734f7"),15,GOLD if focus else EDGE,2)
		var primary: String=group[0]
		var fg := INK if focus else PAPER
		var accent := Color("7a4421") if focus else GOLD
		var title := primary
		if run.kit.rank(primary)>0:
			title+="　升到 %d 级"%(run.kit.rank(primary)+1)
		if run.tale and group.size()==1 and primary in SIMPLE:
			var pic := p+Vector2(49,52)
			if primary in Kit.DEFENSE+Kit.OFFENSE:
				keepsake(7+(Kit.DEFENSE+Kit.OFFENSE).find(primary),pic,72)
			elif primary=="扩散":
				for n in [-1,0,1]:
					icon(run.kit.weapon,pic+Vector2(n*21,absf(n)*12),42,n*0.45)
			else:
				icon(run.kit.weapon,pic,69)
			text(str(i+1)+"　"+title,p.x+96,p.y+42,24,accent,false)
			text(SIMPLE[primary],p.x+96,p.y+78,19,fg,false)
			continue
		text(str(i+1)+"　"+title,p.x+22,p.y+33,21,accent,false)
		var detail := _reward_text(primary)
		paragraph(detail,p+Vector2(21,61),370,17,fg,false)
		var rare := run.kit.rarity(primary)
		text(rare,p.x+363,p.y+31,16,Color("795233") if focus else MINT)
		for j in range(1,group.size()):
			var gift: String=group[j]
			var y := p.y+116+51*(j-1)
			text("+ "+gift,p.x+21,y,17,accent,false)
			paragraph(_reward_text(gift),Vector2(p.x+106,y),288,16,fg,false)

func _reward_text(key_name: String) -> String:
	if key_name=="雪垒":
		var shield := roundi(8*(1.0+0.15*run.kit.rank(key_name)))
		return "大招结束给 %d 点盾，每场两次"%shield
	return run.kit.describe(key_name).replace("。 升级后","。升级后").trim_suffix("。")

func _dialog(title: String, detail: String, choices: Array, actions := []) -> void:
	box(Rect2(192,221,960,332),SHADE,23,EDGE)
	text(title,672,302,36,GOLD)
	paragraph(detail,Vector2(672,359),832,23,PAPER)
	var stride := minf(282,890.0/choices.size())
	for i in choices.size():
		var action: String=actions[i] if not actions.is_empty() else "pick"+str(i)
		button(action,choices[i],Rect2(672+(i-choices.size()*0.5)*stride+6,449,stride-12,57),i==0)


func _chapter_title() -> String:
	return "第"+"一二三四五"[run.story]+"章　"+Run.Tale.TITLES[run.story] if run.tale else Stories.TITLES[run.story]

func _task_line() -> String:
	if not run.tale:
		return Run.Road.ARRIVAL[run.story][run.stage-1]
	if run.plan.activity=="rally":
		return "去"+run.active_site().name+"，举起旗子请乡亲们在桥头等。"
	if run.plan.activity=="challenge":
		return "这是可选挑战。"+key("按 M","按视图键")+" 看地图，选主线就能回来。"
	return Run.Tale.CHAPTERS[run.story][run.stage-1][5]

func _walk_status() -> String:
	if run.can_help():
		if run.plan.activity=="cross" and run.tale.step==1 and run.together<0.85:
			return "在脚印旁停一停，等奶奶和弟弟走过来。"
		return key("按 E ","按 X ")+run.help_action()+"，也可以点它。"
	if run.turn.is_finite():
		return "前面挡住啦。先往"+task_guide.DIRECTIONS[task_guide.sector]+"绕到小旗旁。"
	if run.notice_time>0:
		return run.notice
	if run.is_working():
		return key("左右键选，回车确定。也能直接点或按数字键。","十字键选择，按 A。走开再回来也能继续。")
	if run.tale and run.plan.activity=="wash" and not run.tale.points.is_empty():
		return "小手洗好了！"+task_guide.label+"吧。"
	if run.tale and run.plan.activity=="cross":
		return _task_line()
	if run.can_ride():
		return key("按 E 搭车回乐园，也可继续走。","按 X 搭车回乐园，也可继续走。")
	if run.scene_time>0:
		return run.last_message
	if not run.card_sets.is_empty():
		return key("左右键选，回车确定。也能直接点或按数字键。","十字键切换，按 A 选一份。")
	if run.is_following:
		if run.plan.activity=="rally":
			return _task_line()
		if run.tale and run.story==4 and run.stage==6:
			return "前面是红瓦街。等路上安全了，再招呼大家过来。"
		if guide_line!="":
			return guide_line
		return key("按住 Shift 加速，方向键随时接管。","按住右扳机加速，左摇杆随时接管。")
	if run.tale:
		if run.plan.room>=0 and task_guide.arrival!="":
			return key("按 E 进","按 X 进")+run.active_site().name
		if run.plan.is_station and run.plan.activity!="challenge":
			return "已亮 %d / 3 站。"%run.lights.size()+key("按 N","按 Y")+" 或点电站，自己选顺序。"
		return _task_line()
	if run.plan.is_station:
		return "已点亮 %d / 3 站　%s"%[run.lights.size(),run.active_site().name]
	if run.plan.is_boss:
		return run.active_site().name+"　"+Run.Road.ARRIVAL[run.story][run.stage-1]
	if run.plan.room>=0:
		return run.active_site().name+"　"+(key("按 E 进屋","按 X 进屋") if task_guide.arrival!="" else "走近门口进屋")
	return run.active_site().name+"　靠近就能帮忙"

func _walking() -> void:
	if run.is_working():
		_work()
		return
	var action := run.nearby()
	if not run.card_sets.is_empty():
		_rewards()
		return
	if action.get("id")=="help":
		if run.sites.size()>1 and run.tale.step==0:
			button("next",key("N  换目的地","Y  换目的地"),Rect2(1102,676,210,56),false,19)
		if run.plan.activity=="cross" and run.tale.step==1 and run.together<0.85:
			tag("在这里等一等",Vector2(672,672))
			bar(Vector2(552,699),Vector2(240,14),run.together/0.85,MINT)
		else:
			button("interact",key("E  ","X  ")+action.text,Rect2(519,663,306,70),true,24)
		return
	if not action.is_empty():
		button("interact",key("E  ","X  ")+action.text,Rect2(22,673,273,59),true,20)
	elif run.kit.pocket!="":
		tag("带着"+run.kit.pocket+("、"+run.kit.reserve if run.kit.reserve!="" else ""),Vector2(165,714))
	elif run.on_family_bridge():
		tag("牵好手，慢慢走",Vector2(152,711))
	else:
		tag(key("方向键走路　Shift 跑步","左摇杆走路　按住右扳机跑步"),Vector2(164,711))
	if run.sites.size()>1 and (not run.tale or run.tale.step==0):
		button("next",key("N  换目的地","Y  换目的地"),Rect2(792,676,191,56),false,19)
	var target: String=task_guide.label if run.tale else run.active_site().name
	if run.is_following:
		target="停下"
	else:
		target="去"+target
	button("follow",key("回车  ","A  ")+target,Rect2(994,673,326,61),true,19)

func _work() -> void:
	var work: Dictionary=Run.Tale.WORK[run.work_kind()]
	var step := run.tale.step
	var count: int=work.buttons.size()
	box(Rect2(215,563,914,173),SHADE,20,EDGE)
	var line := run.work_line()
	text(line,672,606,21 if art.width(line,24)>864 else 24,PAPER)
	for i in work.sequence.size():
		draw_circle(Vector2(672+(i-(work.sequence.size()-1)*0.5)*19,627),5,MINT if i<step else (GOLD if i==step else Color("74918c")))
	for i in count:
		var rect := Rect2(672+(i-count*0.5)*278+6,648,266,62)
		var is_hot := active("answer"+str(i),rect) or hover=="" and card_cursor%count==i
		box(rect,GOLD if is_hot else Color("2a6657"),13,GOLD if is_hot else EDGE)
		var center := rect.get_center()
		var pic := center+Vector2(-88,25)
		var offset := 0
		match run.work_kind():
			"clock":
				item(i+1,pic-Vector2(0,25),48)
				offset=23
			"paint":
				festival(9+i,pic,52)
				offset=23
			"care":
				festival(i,pic,52)
				offset=21
			"chime","bell":
				prop(8,pic,42 if i==0 else 31)
				offset=19
			"wash":
				if i==2:
					for j in 3:
						draw_line(pic+Vector2(j*11-13,-38),pic+Vector2(j*11-18,-17+7*(j%2)),Color("60bee1"),6,true)
						draw_circle(pic+Vector2(j*11-18,-17+7*(j%2)),4,Color("9cdafa"))
				else:
					festival(7 if i==0 else 6,pic,39 if i==0 else 48)
				offset=23
			"rail":
				item(4,pic-Vector2(0,24),40+12*i)
				offset=25
		text(str(i+1)+"　"+work.buttons[i],center.x+offset,687,21,INK if is_hot else PAPER)

func _interlude() -> void:
	var scene := run.scene
	var line := scene.line()
	# 旁白放在脚下，交接物和亲手配好的星灯始终留在画面中。
	var width := maxf(476,art.width(line,28)+102)
	var left := (1344-width)/2
	var y := 665.0+22*(1.0-scene.progress(0,0.38))
	box(Rect2(left,y-37,width,78),Color("103b34f0"),22,Color("e2bf7b"),2)
	text(line,672,y+10,28,PAPER)
	if scene.shot.lines.size()>1:
		for i in 2:
			draw_circle(Vector2(664+i*16,y+27),4,GOLD if i==scene.beat() else EDGE)
	button("pause",key("Esc  暂停","菜单  暂停"),Rect2(1189,22,130,48),false,18)
	if scene.age>=0.75:
		button("skip",key("回车  跳过","A  跳过"),Rect2(1160,660,152,52),false,18)

func _playing() -> void:
	if run.is_showing():
		_interlude()
		return
	var kit := run.kit
	var plan := run.plan
	var b := run.battle
	var stats: Dictionary=C.HEROES[kit.hero_id]
	box(Rect2(22,17,276,78),SHADE,16)
	icon(kit.weapon,Vector2(60,55),59)
	if run.tale:
		if kit.unlocked_weapons.size()==2:
			active("weapon",Rect2(27,22,66,66))
			text(key("Tab","LB"),60,93,14,GOLD)
		bar(Vector2(23,101),Vector2(168,22),float(kit.starlight)/kit.star_next(),Color("c4922a"))
		text("星光 %d 级  %d / %d"%[kit.star_level,kit.starlight,kit.star_next()],107,118,15,PAPER,true,3)
		if run.star_time>0:
			var t := 1.0-run.star_time/0.72
			var source := street.position+run.star_origin*street.scale
			for i in 5:
				var p := source.lerp(Vector2(107,112),smoothstep(0,1,t+i*0.04))
				draw_circle(p+Vector2(0,-sin(t*PI)*(30+i*13)),4,GOLD)
	text(stats.name+"　"+Kit.WEAPONS[kit.weapon],99,48,20,PAPER,false)
	bar(Vector2(99,59),Vector2(178,19),float(kit.hp)/kit.maximum(),Color("e06c52") if kit.hp<kit.maximum()*0.35 else Color("62bb7c"))
	text("%d / %d"%[kit.hp,kit.maximum()],188,74,16,Color.WHITE,true,3)
	if kit.shield>0:
		tag("盾 +%d"%kit.shield,Vector2(247,117),Color("246279"))
	task_guide.update(run)
	var is_guided := task_guide.label!=""
	if is_guided:
		box(Rect2(320,15,704,80),SHADE,16)
		task_guide.dial(self,active("compass",task_guide.COMPASS))
		var bottom := 651.0 if run.card_sets.is_empty() else 737.0-_reward_height()-59
		var beacon := task_guide.marker(self,street,bottom,hover=="beacon")
		if beacon.has_area():
			active("beacon",beacon)
	else:
		box(Rect2(336,17,672,69),SHADE,16)
	var task: String=plan.task()
	var info := ""
	match run.phase:
		"inside":
			task=C.HOUSES[run.room_id][0]
			info="去"+run.house_action() if run.has_errand(run.room_id) else "拿好了，从正门或侧门出去吧。"
			if run.notice_time>0:
				info=run.notice
			elif run.is_working():
				info=key("左右键选零件，回车装上，也可以直接点。","十字键选零件，按 A 装上。")
			elif run.has_story_job() and run.can_interact_inside():
				info=key("按 E ","按 X ")+run.house_action()+"。"
			elif guide_line!="" and run.has_errand(run.room_id):
				info=guide_line
		"walk": info=_walk_status()
		"arrival": info=run.last_message
		_: info=_status(b)
	var x := 751 if is_guided else 672
	var title := "%d / %d　%s"%[run.stage,Plan.LENGTH[run.story],task]
	if run.tale:
		title="第"+"一二三四五"[run.story]+"章　"+title
		if plan.activity=="challenge":
			title="可选挑战　"+task
		elif plan.is_station and not run.is_working() and not run.is_following:
			title="第五章　任选电站　已亮 %d / 3 站"%run.lights.size()
		if run.tale.points.size()>1 and run.phase=="walk":
			title+="　%d / %d"%[run.tale.trail_step(plan.activity),run.tale.points.size()]
	text(title,x,48 if is_guided else 46,22,GOLD)
	var font_size := 18
	while font_size>14 and art.width(info,font_size)>(516 if is_guided else 634):
		font_size-=1
	text(info,x,78 if is_guided else 73,font_size,PAPER)
	if run.phase=="arrival":
		return
	button("map",key("M  地图","视图  地图"),Rect2(1048,22,130,48),false,18)
	button("pause",key("Esc  暂停","菜单  暂停"),Rect2(1189,22,130,48),false,18)
	if run.phase=="walk":
		var gain := run.growth_line()
		if gain!="" and not run.is_working():
			tag(gain,Vector2(160,160 if kit.shield>0 else 126),SHADE,MINT,18)
		_walking()
		return
	if run.phase=="inside":
		if run.is_working():
			_work()
			return
		if run.is_making_way():
			tag(key("向右走到脚印上，也可以点脚印","推左摇杆走到右边脚印上"),Vector2(672,692))
			return
		var nearby := run.nearby()
		if run.has_story_job() and nearby.get("id")=="house":
			button("interact",key("E  ","X  ")+nearby.text,Rect2(514,663,316,70),true,23)
			return
		if not nearby.is_empty():
			button("interact",key("E  ","X  ")+nearby.text,Rect2(26,677,237,54),false,20)
		var act_name: String= "去"+run.house_action() if run.has_errand(run.room_id) else "走出正门"
		button("follow",key("回车  ","A  ")+act_name,Rect2(1042,677,270,56),true,20)
		return
	for z: Foe in b.enemies:
		if z.is_leader or z.is_elite:
			bar(Vector2(437,91),Vector2(470,19),float(z.hp)/z.maximum,Color("c96341"))
			var leader: String=Stories.BOSSES[run.story] if z.is_leader else Plan.ELITES[plan.elite]
			text(leader+"　%d / %d"%[z.hp,z.maximum],672,107,16,Color.WHITE,true,4)
			if z.is_leader and kit.hero_id in [1,3]:
				tag("破防 %d / 3"%z.cracks,Vector2(966,108))
			break
	if b.meal>0:
		tag("吃饭中  %.1f"%b.meal,Vector2(672,146))
	elif b.hint_left>0 and b.summary not in ["守住了！赶走剩下的追兵","回光圈，开始守塔"]:
		tag(b.summary,Vector2(672,150))
	elif b.is_defending and b.away>0:
		tag("快回光圈！还剩 %.1f 秒"%(5.0-b.away),Vector2(672,144),Color("973919"))
	elif guide_line!="" and not b.is_cleared and b.hint_left<=0:
		tag(guide_line,Vector2(672,144))
	if b.is_cleared:
		var finish := plan.objective() if b.field.goal!=Vector2.ZERO and not b.objective_done() else "继续走"
		button("finish",key("回车　","A　")+finish,Rect2(522,677,300,58),true,23)
		if b.field.chest!=Vector2.ZERO and not b.is_box_open:
			button("interact",key("E  ","X  ")+run.supply_label(run.loot()),Rect2(858,680,320,51),false,19)
	else:
		var status := "等候来敌"
		if b.meal>0:
			status="吃饭中"
		elif b.dodge>0:
			status="闪避中"
		elif b.enemies.size()>0:
			status="自动普攻" if b.nearest(b.hero.pos,Battle.Weapons.reach(b)) else "靠近追兵"
		tag(status,Vector2(977,718),SHADE,MINT,18)
		button("dodge",("%.1f 秒"%b.dodge_cd) if b.dodge_cd>0 else key("空格  闪避","B  闪避"),Rect2(1056,686,133,51),false,18)
		var cast_rect := Rect2(1198,686,120,51)
		if Battle.Weapons.can_cast(b):
			button("cast",key("K  大招","Y  大招"),cast_rect,true)
		else:
			var wait := "大招待命" if b.enemies.is_empty() or b.meal>0 or b.dodge>0 else "靠近放招"
			if b.cooldown>0:
				wait="%.1f 秒"%maxf(0.1,b.cooldown)
			active("wait",cast_rect)
			box(cast_rect,SHADE,12,Color("93a890"),1.8)
			text(wait,1258,719,18,Color("d4ddce"))
		if run.near_box() or run.near_machine():
			var use_text := run.supply_label(run.loot()) if run.near_box() else "用"+plan.mechanism()
			if not run.near_box() and b.bell_target()!=null:
				use_text="现在敲钟！"
			button("interact",key("E  ","X  ")+use_text,Rect2(512,680,320,55),true,20)
		elif plan.is_tower and b.is_defending and b.away>0:
			button("follow",key("回车  回到塔边","A  回到塔边"),Rect2(553,681,238,53),true)
		elif plan.is_tower and not b.is_defended and not b.is_failed and not b.field.in_ring(b.hero.pos):
			button("follow",key("回车  去守塔","A  去守塔"),Rect2(553,681,238,53),true)
	if kit.pocket!="":
		button("use",key("Q  ","左摇杆  ")+kit.pocket,Rect2(22,684,193,52),false,19)
		icon(8+Kit.SUPPLIES.find(kit.pocket),Vector2(244,710),48)
		if kit.reserve!="":
			icon(8+Kit.SUPPLIES.find(kit.reserve),Vector2(298,710),42)
	else:
		tag("口袋空着",Vector2(92,725))
	if b.spirit>0:
		tag(Kit.SPIRITS[b.spirit_id]+"　%.1f 秒"%b.spirit,Vector2(170,163),SHADE,GOLD)
	if b.wood>0:
		tag("护板",Vector2(73,155))
	if b.next_wave>0 and b.enemies.is_empty() and b.hints.has("scout") and not b.is_cleared:
		var spots := b.field.arrivals(plan,b.wave,b.hero.pos,plan.wave(b.wave).size())
		tag("下波从"+("左" if spots[0].x<672 else "右")+"边来",Vector2(672,134))
	if show_hint>0:
		var pt := b.field.chest if b.field.chest!=Vector2.ZERO and not b.is_box_open else b.machine
		if b.is_cleared and b.field.goal!=Vector2.ZERO:
			pt=b.field.goal
		elif plan.is_tower and not b.is_defended:
			pt=b.field.post
		if pt!=Vector2.ZERO:
			Art.companion(self,street.to_global(pt-Vector2(0,111)),54)

func _status(b: Battle) -> String:
	if b.is_cleared:
		if b.field.goal!=Vector2.ZERO and not b.objective_done():
			return "按"+key("回车","A")+"去"+b.plan.objective()+"，或直接走出去让乡亲帮忙。"
		if b.field.chest!=Vector2.ZERO and not b.is_box_open:
			return "追兵散啦！红箱留在原地，回头可以来拿。"
		return "追兵散啦！继续往前走吧。"
	if b.is_defending:
		return "守住光圈 %.1f / %d 秒　哨塔 %d / 100"%[b.hold,b.plan.hold_time(),b.tower_hp]
	if b.is_failed:
		return "哨塔失守　赶走最后的追兵"
	if b.is_defended:
		return "守塔成功　赶走剩下的追兵"
	if b.plan.is_boss:
		if run.story==3:
			for enemy in b.enemies:
				if enemy.is_leader:
					if enemy.reveal>=2:
						return "真身露出来啦！躲开脚下的红圈，继续打。"
					return "靠近红灯倒着转的捣蛋鬼，再打 %d 下！"%(2-enemy.reveal)
		if run.story==1:
			for enemy in b.enemies:
				if enemy.is_leader:
					if b.bell_target()!=null:
						return "红圈盖住金钟啦！可以敲钟，也可以让鼓声敲。"
					if enemy.stagger>0:
						return "鼓手停下来啦，趁现在出手！"
					if enemy.attack_count%3==2:
						if enemy.windup>0:
							return "躲开红圈，下回早点到金钟旁。"
						return "第三拍要来了，站在金钟旁等红圈。"
					return "第 %d 拍　躲开红圈。第三拍再去金钟旁。"%(1+enemy.attack_count%3)
		return Plan.BEFORE[run.story]
	if b.cart!=Vector2.ZERO:
		return ("果车" if run.story==0 else "乡亲")+"走到 %d%%　还剩 %d 只追兵"%[roundi(inverse_lerp(205,1084,b.cart.x)*100),b.enemies.size()]
	if b.plan.is_elite:
		return ["撞墙后，趁它晕头转向时打。","打开水闸，趁它转身时打。","看见它吹哨就打断它。"][b.plan.elite]
	if b.plan.is_tower and b.wave==2 and b.enemies.is_empty():
		return "准备守塔！快进光圈。"
	var total := 2 if b.plan.is_tower else b.plan.wave_count
	var sub := "　"+b.plan.title()
	if not b.field.apples.is_empty():
		var baskets := 0
		for i in b.field.apples.size():
			baskets+=(b.gathered>>i)&1
		sub="　额外护盾　苹果 %d / 3"%baskets
	elif b.plan.story==1 and b.plan.stage<4 and b.plan.activity!="challenge":
		sub="　零件已收好" if b.objective_done() else "　靠近零件能缩短大招冷却"
	elif b.plan.is_station and not run.tale:
		sub="　靠近"+b.plan.mechanism()+"可以用机关"
	elif b.plan.is_crossing:
		sub="　"+Plan.BRIDGES[b.plan.bridge]
	if b.enemies.is_empty() and b.next_wave>0:
		return ("追兵快到了！" if b.wave==0 else "下一波 %.1f 秒"%maxf(0.1,b.next_wave))+sub
	return "第 %d / %d 波　剩 %d 只"%[b.wave,total,b.enemies.size()]+sub

func _pause() -> void:
	box(Rect2(382,110,580,526),SHADE,23,EDGE)
	text("歇一会儿",672,183,38,GOLD)
	text(_chapter_title()+"    第 %d 段"%run.stage,672,227,20,MINT)
	button("back","继续",Rect2(484,260,376,59),true)
	button("journal","路线和本领",Rect2(484,331,376,54))
	button("manual","怎么玩",Rect2(484,397,376,54))
	button("home","保存并回首页",Rect2(484,463,376,54))
	text("亲子模式" if run.is_family else "标准模式",672,581,19,GOLD)

func _route_name(row: Dictionary, index: int) -> String:
	if row.seconds==0:
		return ERRANDS.get(row.site.get("action",""),"进屋")
	if run.story==Stories.TRAIN and index==0:
		return "夺钥匙"
	if row.path=="tower" and not row.extra:
		return "失守"
	return RISK[row.path]

func _journal() -> void:
	box(Rect2(89,55,1166,643),SHADE,22,EDGE)
	var kit := run.kit
	text(_chapter_title(),672,120,35,GOLD)
	_progress(169)
	var current := "自选电站" if not run.plan else run.plan.task()
	text("这一关　"+current,360,238,23,GOLD)
	var next := run.stage
	for i in Plan.LENGTH[run.story]:
		var name_text: String=Run.Tale.CHAPTERS[run.story][i][4] if run.tale else Plan.TASKS[run.story][i]
		if not run.tale and i>=next and i+1 in Plan.RISKS[run.story] and kit.extras<2:
			name_text+="　有高风险岔路"
		if i<run.history.size():
			var h: Dictionary=run.history[i]
			name_text=(h.task if run.tale else h.name)+"　"+_route_name(h,i)
		elif i==next-1:
			name_text=current
		text("%d　%s"%[i+1,name_text],170,283+i*36,20,GOLD if i==next-1 else (MINT if i<next else PAPER),false)
	draw_line(Vector2(623,229),Vector2(623,549),Color("70998a"),1)
	icon(kit.weapon,Vector2(709,253),73)
	text(Kit.WEAPONS[kit.weapon]+"　"+kit.upgrade+("Ⅱ" if kit.enhanced else "")+"　熟练 %d"%kit.mastery,766,260,22,GOLD,false)
	var learned := []
	for item in kit.ranks:
		learned.append(item+str(kit.rank(item)))
	paragraph("本领　"+("还没选" if learned.is_empty() else "、".join(learned)),Vector2(691,324),489,19,PAPER,false)
	paragraph("遗物　"+("暂无" if kit.relics.is_empty() else "、".join(kit.relics)),Vector2(691,409),489,19,PAPER,false)
	text("口袋　"+("空" if kit.pocket=="" else kit.pocket)+("、"+kit.reserve if kit.reserve!="" else ""),691,466,19,MINT,false)
	text("生命 %d / %d　护盾 %d　移速 %d"%[kit.hp,kit.maximum(),kit.shield,kit.speed()],691,515,19,PAPER,false)
	var bonus := "已拿 %d / 2 次额外奖励"%kit.extras
	if run.tale:
		bonus="星光 %d 级　已守 %d 座塔"%[kit.star_level,run.cleared.filter(func(id):return id.begins_with("tower")).size()]
	text(bonus+"　　"+("已换过牌" if kit.is_rerolled else "还可换一次牌"),691,552,18,MINT,false)
	button("back","返回",Rect2(421,599,143,54),true)
	button("map","全镇位置",Rect2(583,599,161,54))
	button("ledger","本局账本",Rect2(763,599,161,54))
	if run.phase=="fight":
		button("guide","叫精灵指路",Rect2(169,599,193,54))

func _ledger() -> void:
	box(Rect2(75,48,1194,650),SHADE,22,EDGE)
	text("本章账本" if run.tale else "本局账本",141,119,33,GOLD,false)
	text(_chapter_title()+"　"+Kit.WEAPONS[run.kit.weapon],753,114,21,PAPER)
	for header in [[142,"关"],[193,"地点"],[386,"路线"],[491,"所得"],[873,"生命"],[1005,"用时"],[1114,"秒伤"]]:
		text(header[1],header[0],177,19,MINT,false)
	draw_line(Vector2(133,191),Vector2(1211,191),Color("699384"),1)
	if run.history.is_empty():
		text("过完第一关，就能在这里查看所得和战斗用时。",672,365,24,PAPER)
	for i in run.history.size():
		var row: Dictionary=run.history[i]
		var y := 226+45*i
		var path := _route_name(row,i)
		var items: Array=row.cards.duplicate()
		if row.supply!="":
			items.push_front(row.supply)
		var line: String="、".join(items) if not items.is_empty() else row.task
		text(str(i+1),142,y,20,GOLD,false)
		text(row.name,193,y,16 if art.width(row.name,19)>185 else 19,PAPER,false)
		text(path,386,y,18,MINT,false)
		text(line,491,y,17 if art.width(line,19)>366 else 19,PAPER,false)
		text("%d / %d"%[row.hp,row.maximum],873,y,18,PAPER,false)
		text("%.1f 秒"%row.seconds if row.seconds>0 else "—",1005,y,18,PAPER,false)
		text("%.1f"%(row.damage/row.seconds) if row.seconds>0 else "—",1114,y,18,GOLD,false)
	var note := "秒伤按实际扣掉的敌人生命计算，计入转火和换波。清场后取物、选牌和暂停都不计时。"
	if run.tale:
		note="星光 %d 级　成长箱 %d / 14　已逛 %d / 18 栋屋子"%[run.kit.star_level,run.treasures.size(),run.visited.size()]
	text(note,672,589,18,MINT)
	button("back","返回",Rect2(538,615,268,52),true)

# 地图和切换键优先列出三座电站，保留原下标，以便旧存档仍指向同一地点。
func _site_order() -> Array:
	var ids := range(run.sites.size())
	if not run.tale or not run.plan.is_station:
		return ids
	var posts := ids.filter(func(i): return run.sites[i].route=="road")
	return posts+ids.filter(func(i): return run.sites[i].route!="road")

# 打开地图时计算一次。实线指向玩家选中的第一站，余下各站沿街道画虚线。
var station_legs := []

func _station_lines(rect: Rect2, unit: Vector2) -> void:
	for i in station_legs.size():
		var points: PackedVector2Array=station_legs[i].path
		if points.size()<2:
			continue
		var line:=PackedVector2Array()
		for p in points:
			line.append(rect.position+p*unit)
		if i==0:
			draw_polyline(line,INK,6,true)
			draw_polyline(line,GOLD,3.5,true)
		else:
			var curve:=Curve2D.new()
			for p in line:
				curve.add_point(p)
			var length:=curve.get_baked_length()
			for d in range(0,ceili(length),10):
				draw_line(curve.sample_baked(d),curve.sample_baked(minf(d+6,length)),Color("fff0a6"),2.5,true)

func _map() -> void:
	box(Rect2(35,40,1274,652),SHADE,22,EDGE)
	var rect := Rect2(61,75,864,576)
	var is_roaming := run.phase=="walk" and run.card_sets.is_empty()
	draw_texture_rect(Art.TOWN,rect,false)
	draw_rect(rect,Color("17392b3d"))
	var unit := rect.size/C.SIZE
	var area := Run.Tale.region(run.story) if run.tale else run.town.bounds
	if run.tale:
		var field := Rect2(rect.position+area.position*unit,area.size*unit)
		var dim := Color("0d2726a8")
		draw_rect(Rect2(rect.position,Vector2(rect.size.x,field.position.y-rect.position.y)),dim)
		draw_rect(Rect2(rect.position.x,field.end.y,rect.size.x,rect.end.y-field.end.y),dim)
		draw_rect(Rect2(rect.position.x,field.position.y,field.position.x-rect.position.x,field.size.y),dim)
		draw_rect(Rect2(field.end.x,field.position.y,rect.end.x-field.end.x,field.size.y),dim)
		for closed in Run.Tale.locked(run.story).values():
			draw_rect(Rect2(rect.position+closed.position*unit,closed.size*unit),dim)
	text(_chapter_title() if run.tale else "右江河谷",1115,108,26 if run.tale else 33,GOLD)
	var objective := run.plan.task()
	if run.tale and run.plan.is_station and run.route=="road" and not run.is_working():
		objective="任选电站"
	text("%d / %d　%s"%[run.stage,Plan.LENGTH[run.story],objective],1115,148,20,PAPER)
	var label := "走到金旗旁就能帮忙。"
	if run.tale and run.plan.is_station:
		label="实线去当前站，虚线指下一站　%d / 3"%run.lights.size()
	elif run.tale and run.plan.is_crossing:
		label="从"+Plan.BRIDGES[run.plan.bridge]+"往东走，跟着脚印过桥。"
	elif run.tale:
		label="亮处能回头逛，蓝塔可选守。"
	elif run.plan.is_station:
		label="已亮 %d / 3 站，先去哪儿都行。"%run.lights.size()
	elif run.is_escorting():
		label="跟着你走的伙伴会一起到达。"
	elif run.plan.is_crossing:
		label="这一次从"+Plan.BRIDGES[run.plan.bridge]+"过河。"
	if not is_roaming:
		label="回到街上再选目的地。"
		if not run.card_sets.is_empty():
			label="挑好本领，再去下一站。"
		elif run.battle:
			label=run.plan.task()+"　战斗暂停中"
		elif run.room:
			label=C.HOUSES[run.room_id][0]+"　·　屋里"
	text(label,1115,182,17,MINT)
	button("back","回到镇上" if is_roaming else "返回",Rect2(955,595,150,51),true,19)
	if not stack.has("journal"):
		button("journal","本领和账本",Rect2(1117,595,162,51),false,18)
	else:
		button("ledger","本局账本",Rect2(1117,595,162,51),false,18)
	if run.tale:
		for job in run.chores:
			if job.open and job.index not in run.repaired:
				draw_circle(rect.position+job.at*unit,3.5,Color("ffe6b5") if job.kind=="清理" else Color("ff9571"))
		for site in run.camps:
			if site.kind=="tower" and site.id not in run.cleared:
				var pin: Vector2=rect.position+site.at*unit
				draw_circle(pin,9,INK)
				draw_circle(pin,7,Color("60bfff"))
		for chest in run.growth_boxes():
			if chest.id in run.discovered and chest.id not in run.treasures:
				var pin: Vector2=rect.position+chest.at*unit
				draw_rect(Rect2(pin-Vector2(7,6),Vector2(14,12)),GOLD)
				draw_rect(Rect2(pin-Vector2(5,4),Vector2(10,8)),Color("c13723"))
	var path := PackedVector2Array()
	for past in run.history:
		path.append(rect.position+past.site.at*unit)
	if path.size()>1:
		draw_polyline(path,Color("684221bd"),6,true)
		draw_polyline(path,Color("ffe9b4cd"),2,true)
	_station_lines(rect,unit)
	for done in path:
		draw_circle(done,6,INK)
		draw_circle(done,4,MINT)
	if is_roaming:
		var nearest := -1
		var distance := INF
		for index in run.caches.size():
			var cache: Dictionary=run.caches[index]
			if cache.open:
				continue
			var delta := Field.area_distance(cache.at,run.outside)
			if delta<distance:
				distance=delta
				nearest=index
		# 电车篇可同时有六条路。留一行给最近的漏开红箱，写清楚会不会替换口袋里的物品。
		var spacing := 44 if run.sites.size()==6 and nearest>=0 else 51
		var y := 202
		for i in _site_order():
			var goal: Dictionary=run.sites[i]
			var target_name: String=goal.name
			if run.tale:
				if run.tale.step>0 and i!=run.stop:
					continue
				if goal.route!="road":
					target_name="可选　"+goal.task+"　"+target_name.get_slice(" · ",0)
				elif goal.station>=0:
					target_name=goal.name+"　找"+run.tale.partner(run.kit.hero_id,goal.station)
					for n in station_legs.size():
						if station_legs[n].station==goal.station:
							target_name=str(n+1)+"　"+target_name
				else:
					target_name="主线　"+goal.task
			elif goal.route=="road" and run.sites.size()>1:
				target_name+=" · 大路"
			button("target/"+str(i),target_name,Rect2(951,y,328,spacing-6),i==run.stop,18)
			y+=spacing
		if nearest>=0:
			var cache: Dictionary=run.caches[nearest]
			button("cache/"+str(nearest),"　　红箱　"+run.supply_label(cache.key),Rect2(951,y,328,41),false,18)
			prop(1,Vector2(982,y+36),34)
			y+=50
		if y<380:
			var clue: String=Plan.BEFORE[run.story] if run.plan.is_boss else run.last_message
			if run.tale:
				clue=_task_line()
			text(Run.Tale.GOALS[run.story] if run.tale else Stories.TITLES[run.story],1115,423,20,GOLD)
			paragraph(clue,Vector2(1115,458),319,18,PAPER)
	else:
		_map_tip()
	for zone in C.ZONES.size():
		var pos := rect.position+C.zone(zone)*unit
		var is_here := C.nearest_zone(run.focus())==zone
		var is_lit: bool= zone in run.lights or zone==9 and run.flags.get("power",false)
		var hot := is_roaming and active("zone/"+str(zone),Rect2(pos-Vector2(39,37),Vector2(78,47)))
		draw_circle(pos,7,INK)
		draw_circle(pos,5,GOLD if hot or is_lit else PAPER)
		var is_open := not run.tale or Run.Tale.accessible(run.story,C.zone(zone))
		if is_lit and run.tale and run.story==4:
			draw_arc(pos,10,0,TAU,24,MINT,3,true)
		text(C.ZONES[zone][0],pos.x,pos.y-15,17,GOLD if hot or is_here or is_lit else (PAPER if is_open else Color("a0b1aa")),true,5)
	var house_name := ""
	for i in C.HOUSES.size():
		var door := rect.position+C.door(i)*unit
		var hot := is_roaming and active("visit/"+str(i),Rect2(door-Vector2(12,12),Vector2(24,24)))
		var ink := MINT if i in run.visited else (GOLD if hot else PAPER)
		var is_open := not run.tale or Run.Tale.accessible(run.story,C.door(i))
		if not is_open:
			ink=Color("84928d")
		draw_rect(Rect2(door-Vector2(6,3),Vector2(12,10)),INK)
		draw_rect(Rect2(door-Vector2(4,3),Vector2(8,8)),ink)
		draw_colored_polygon(PackedVector2Array([door-Vector2(9,2),door-Vector2(0,10),door+Vector2(9,-2)]),Color("a13a25") if not hot else GOLD)
		if hot:
			house_name=C.HOUSES[i][0]+"　"+((run.house_item(i) if run.has_errand(i) else "去过了") if is_open else "不在这章")
	for i in run.sites.size():
		var goal: Dictionary=run.sites[i]
		if run.tale and run.tale.step>0 and i!=run.stop:
			continue
		var pt: Vector2=rect.position+(run.destination() if i==run.stop else goal.at)*unit
		if run.tale and goal.station>=0:
			draw_circle(pt,10,INK)
			draw_colored_polygon(PackedVector2Array([pt+Vector2(3,-9),pt+Vector2(-6,1),pt+Vector2(0,1),pt+Vector2(-3,9),pt+Vector2(6,-2),pt+Vector2(1,-2)]),GOLD)
		draw_arc(pt,13 if run.stop==i else 10,0,TAU,26,GOLD if goal.route=="road" else Color("e87f44"),3,true)
	for cache in run.caches:
		if not cache.open:
			var point: Vector2=rect.position+cache.at*unit
			draw_line(point,point+Vector2(12,12),GOLD,2)
			prop(1,point+Vector2(17,29),25)
	var hero := rect.position+run.focus()*unit
	draw_circle(hero,10,PAPER)
	draw_circle(hero,7,Color("1650a0"))
	text("你",hero.x,hero.y+27,17,Color("fff3c1"),true,5)
	text("蓝塔　金圈主线　红箱成长　小点帮忙" if run.tale else "蓝点是你，金圈是任务",1115,535,16,PAPER)
	var caption := "小屋可进　已去过 %d / 18 栋"%run.visited.size()
	if run.tale:
		caption="小镇修复度 %d / 32　已逛 %d / 18 栋"%[run.repaired.size(),run.visited.size()]
	text(house_name if house_name!="" else caption,1115,566,17,GOLD)

func _map_tip() -> void:
	var hero := Vector2(1115,285)
	var clue := run.last_message
	var help := key("按回车带路，Tab 换武器，N 换方向。","按 A 带路，Y 可以换个方向。")
	if run.battle:
		var b := run.battle
		icon(run.kit.weapon,hero,100)
		clue=_task_line()
		if run.plan.activity=="challenge":
			clue="完成挑战后还要回到刚才的任务。"
		help=key("自动普攻，按 K 放大招，空格闪避。","自动普攻，按 Y 放大招，B 闪避。")
		if b.is_cleared:
			clue="清场了，附近没开的红箱可以稍后回来拿。"
			help=key("按回车去交任务。","按 A 去交任务。")
		elif run.plan.is_boss:
			clue=Plan.BEFORE[run.story]
		elif run.plan.is_tower:
			clue="追兵不能把你推出圈。自己离开五秒或塔倒了，就拿不到额外奖励。" if run.is_family else "留在光圈内保护哨塔。离开五秒或塔倒了，就拿不到额外奖励。"
		elif b.escort!=Vector2.ZERO:
			clue="站在果车旁，每次少受 2 点伤害。" if run.story==0 else "守在乡亲旁，每次少受 2 点伤害。"
	elif run.room:
		Art.figure(self,0,hero+Vector2(0,60),120)
		clue=Indoor.DETAILS[run.room_id]
		if run.early_visit(run.room_id):
			clue=Run.Tale.EARLY_VISITS[run.room_id][3]
		help=key("按回车找物品，办完事再按一次出门。","按 A 找物品，办完事再按一次出门。")
		if run.has_story_job():
			clue=run.work_line() if run.is_working() else run.house_action()
			help=key("按回车带路，靠近按 E 动手。","按 A 带路，靠近按 X 动手。")
			if run.is_making_way():
				help=key("用方向键走到右边的脚印上。","用左摇杆走到右边的脚印上。")
	else:
		Art.figure(self,0,hero+Vector2(0,60),120)
		help=key("按 1、2 或 3 挑一份本领。","十字键挑选，按 A 收下本领。")
	paragraph(clue,Vector2(1115,381),321,18,PAPER)
	paragraph(help,Vector2(1115,464),321,17,MINT)

func _manual() -> void:
	box(Rect2(118,56,1108,644),SHADE,22,EDGE)
	text("河谷冒险手册",672,122,36,GOLD)
	var lines := [
		["走走看看",key("方向键或点地面走，Shift 跑步。按 M 看图，亮处能回头找小屋和红箱。","左摇杆走，按住右扳机跑。按视图键看图，亮处能回头找小屋和红箱。")],
		["看方向",key("指针朝向任务。点小旗或按回车带路，方向键接管。Tab 换武器，N 换目的地。","指针朝向任务。按 A 带路，按住右扳机加速，左摇杆接管。Y 换目的地。")],
		["遇到追兵",key("靠近自动攻击。按一次 K 放大招。空格闪避地上的红斜线。","靠近自动攻击。按一次 Y 放大招。B 闪避，肩键换武器。")],
		["开箱进屋",key("E 开红箱、进屋或用机关，Q 用口袋里的补给。","X 开红箱、进屋或用机关，按左摇杆用口袋里的补给。")],
		["一起动手",key("靠近按 E 或点物品。洗手、修钟、配色，用左右键选，回车确认。","靠近按 X 动手。洗手、修钟、配色，用十字键选，按 A 确认。")],
		["学本领","帮忙、开箱和战斗能攒星光。升级自己挑本领，换章后全都留着。"],
		["可选挑战","走近精英就开打。到哨塔旁敲钟，守好光圈就能打开成长箱。"],
		["打首领","躲开红色预警再靠近。冰和风攒满三格能破防，趁机放大招。"]
	]
	if run and not run.tale:
		lines[0][1]=key("方向键或点地面走，Shift 跑步，按 M 看地图。","左摇杆走，按住右扳机跑。按视图键看地图。")
		lines[4]=["收好货物",key("清场后走到货物边，或按回车。按 1、2、3 挑本领。","清场后走到货物边，或按 A。十字键选本领，A 收下。")]
		lines[5]=["额外奖励","精英给遗物，守塔给本领，每篇最多两次。"]
		lines[6]=["守住哨塔","亲子守 12 秒，标准守 16 秒。离开光圈五秒或塔倒会失去补给。"]
	for i in lines.size():
		text(lines[i][0],195,184+i*51,21,MINT,false)
		text(lines[i][1],356,184+i*51,20,PAPER,false)
	button("back","知道了",Rect2(514,593,316,56),true)

func _result() -> void:
	var won := run.phase=="won"
	if won and run.tale and run.tale.is_series:
		_reunion()
		return
	box(Rect2(257,94,830,567),SHADE,24,EDGE)
	text(Stories.ENDINGS[run.story] if won else "先歇一会儿吧",672,183,41,GOLD)
	var outcome: String=Stories.FINALES[run.story] if won else ("可以从本关满血再试。" if run.is_family else "这次走到第 %d 关。下次试试另一条路！"%run.stage)
	if run.tale:
		outcome=run.last_message if won else ("原地满血再试一次，之前做的事都还在。" if run.is_family else "从本章开头再试，之前完成的章节都留着。")
	text(outcome,672,235,23,PAPER)
	text("用时 %s　　赶走 %d 只"%[clock(run.elapsed),run.kills if won else run.kills+run.battle.kills],672,301,21,MINT)
	text("亲子模式" if run.is_family else "标准模式",672,351,20,GOLD)
	if won:
		var data := Journey.read(Progress.best_path(best_path,run.is_family))
		var record = data.get("stories",{}).get(str(run.story),{})
		if record.has("seconds"):
			text("本篇最快 "+clock(record.seconds),672,397,19,PAPER)
	button("retry",("满血重试" if run.is_family else "重试本章") if not won else "再玩一次",Rect2(548,441,248,57),true)
	button("ledger","本局账本",Rect2(407,521,248,57))
	button("home","回到首页",Rect2(687,521,248,57))
	if won:
		button("replay",key("R　重看结局","重看结局"),Rect2(548,594,248,47),false,18)

func _reunion() -> void:
	var memories := run.tale.past
	var total := run.elapsed
	for past in memories:
		total+=past.seconds
	var helped := "奶奶" if memories[2].companion==0 else "弟弟"
	var notes := ["洗干净手，分苹果给奶奶和弟弟","敲出大、小、大，和师傅修好钟",
		"修好桥栏，陪"+helped+"过右江","清理水渠，用旧布做了三盏灯","让祖孙先检票，接大家一起回家"]
	box(Rect2(166,49,1012,642),SHADE,24,EDGE,2)
	text("团圆饭开啦！",672,124,41,GOLD)
	text("一家人一起走完了五章　用时 "+clock(total),672,168,22,PAPER)
	for i in 5:
		var y := 225+i*56
		text(Run.Tale.TITLES[i],232,y,21,GOLD,false)
		text(notes[i],472,y,21,PAPER,false)
		text(clock(memories[i].seconds if i<4 else run.elapsed),1041,y,19,MINT)
	for i in 3:
		festival(9+memories[3].colors[i],Vector2(844+i*42,411),54)
	text("小镇修复 %d / 32　走访 %d / 18 栋　成长箱 %d / 14　星光 %d 级"%[run.repaired.size(),run.visited.size(),run.treasures.size(),run.kit.star_level],672,493,19,MINT)
	button("home","回到首页",Rect2(239,522,263,58),true)
	button("replay",key("R　重看结局","重看结局"),Rect2(540,522,263,58))
	button("ledger","末班车账本",Rect2(841,522,263,58))
	button("retry","再玩一次五章",Rect2(540,602,263,50),false,18)

