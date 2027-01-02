extends "res://scripts/chronicle.gd"

const LINES_RU=[
 [
  "Рейнар? За воротами кто-то зовёт меня твоим голосом.",
  "Я здесь, у костра. Эйден, что бы ты ни услышал, не отвечай."
 ],
 [
  "Я уже ответил. Смотри, второй огонь. Это из-за меня?",
  "Разберёмся утром. Пока ты строишь дом, я соберу людей."
 ],
 [
  "У колодца пропали двое. На земле осталась только эта карта.",
  "На ней почерк Морвена. Следы ведут к ведьме, через топь."
 ],
 [
  "Она знала моё имя. А когда засмеялась, я услышал себя.",
  "На косяке вырезан знак храма. Такой же был на ключе старика."
 ],
 [
  "Рейнар, стой! Видишь нити на песке? Они тянутся к гнезду.",
  "Я видел там сумку Морвена. Сможешь прикрыть меня?"
 ],
 [
  "Под нашими домами целый город. Зачем Морвен спустился туда?",
  "Ему обещали вернуть семью. Представь, что ты услышал голос матери."
 ],
 [
  "Мы собрали камни, а трещина только шире. Что мы наделали?",
  "Посмотри на рисунок. Камни держали дверь снаружи. Мы сняли засовы."
 ],
 [
  "Значит, Ноктар звал меня, чтобы я сам открыл ему дверь?",
  "Да. Но печать можно собрать заново. С той стороны."
 ],
 [
  "Третий огонь! Дракон летит прямо на нас!",
  "Опустите луки! Это Игнар. Он дал слово хранителям."
 ],
 [
  "Рейнар, у ворот опять твой голос. Как мне узнать, кто настоящий?",
  "Помнишь кривую балку на крыше? Я держал её, пока ты забивал гвоздь."
 ],
 [
  "Игнар один держит разлом. Он же не выдержит!",
  "Он просил запомнить имена. Давай начнём с тех двоих у колодца."
 ],
 [
  "Если я закрою врата изнутри, как ты узнаешь, что я жив?",
  "Я буду зажигать фонарь. А ты ответь мне три раза."
 ],
 [
  "Я вижу твой фонарь. Подожди, я попробую ещё раз.",
  "Один. Второй. Третий! Эйден, я вижу тебя!"
 ],
 [
  "Ты всё-таки узнал меня. Даже когда я молчал.",
  "Ты трижды постучал по балке. Так же, как в тот первый вечер."
 ],
 [
  "Слышишь? У колодца снова смеются дети. Мы успели.",
  "В списке Морвена больше нет пропавших. Теперь пойдём домой."
 ]
]
const TITLES=["Чужой голос","Два огня","У колодца","Смех в топи","Шёлк на песке","Цена обещания","Снятые засовы","Ловушка Ноктара","Слово дракона","Кривая балка","Два имени","Условный знак","Три огня","Стук в дверь","Возвращение"]
const WITCH=preload("res://assets/regions/sites_192.png")
var mouth_levels:=PackedByteArray()

func show_echo(canvas,id:int,t:float,view:Vector2)->void:
	c=canvas
	time=t
	camp=true
	var cut:=int(t>=6)
	var local:=t-6*cut
	var night:=id in [0,3,5,6,7,10,11,12]
	var close:=local>2.65
	var focus:=Vector2((482 if cut==0 else 798) if close else 640,334)
	zoom=minf(view.x/1280,view.y/720)*(1.39 if close else 1.0)*(1.0+0.024*local)
	offset=view*0.5-focus*zoom
	place_at()
	var tint:=Color("acf5ae") if id==3 else (Color("ffc26e") if id==4 else Color.WHITE)
	c.draw_texture_rect_region(SKY,Rect2(-815,-60,2270,817),Rect2(10,448 if night else 4,1754,432),tint)
	if id in [6,7,10,11]: rift(t,0.64+0.15*sin(t*3))
	if id==4:
		for j in 7:
			var p:=Vector2(638+sin(j*41)*69,419+j*12+sin(t*3+j)*8)
			for k in 8:
				var a:=Vector2(1 if k<4 else -1,0)
				var knee:=p+a*16+Vector2(0,k%4*6-18+sin(t*9+k)*4)
				seg(p,knee,3,Color("422329"))
				seg(knee,p+a*26+Vector2(0,k%4*7-11),2,Color("ffefb4"))
			dot(p,11,Color("ffdd91"))
			dot(p+Vector2(4,1),3,Color("831833"))
		for j in 7: seg(Vector2(640,495),Vector2(1010,370+j*23),1,Color("ffffee99"))
	elif id==3:
		var witch:=Vector2(643,415+3*sin(t*2))
		glow(witch-Vector2(0,93),135,144,Color("7ad740"))
		place_at(witch,0.05*sin(t*3))
		c.draw_texture_rect_region(WITCH,Rect2(-112,-224,224,224),Rect2(192*(2 if 3.2<t and t<5.7 else 1),0,192,192))
		var orb:=witch+Vector2(-63-87*smoothstep(3,5.6,t),-141+24*sin(2*t))
		glow(orb,55,55,Color("79ff22"))
		dot(orb,9+sin(t*8)*3,Color("e5ffd3"))
		for j in 16:
			var q:=fposmod(t*0.38+j*0.73,1)
			dot(witch+Vector2(sin(j*31+q*7)*94,-q*235),4*sin(PI*q),Color("caff69"))
	elif id in [0,1,11,12]:
		for j in 3:
			var p:=Vector2(556+j*84,161+absf(j-1)*26)
			dot(p,16,Color("20172a"))
			if (j<1+id if id<2 else t>6.2+1.6*j):
				glow(p,97,97,Color("ff9f3c"))
				dot(p,10+sin(7*t),Color("fffed6"))
	elif id==8:
		var f:int=[0,1,2,3,4,5,2,1][int(t*9)%8]
		place_at(Vector2(1480-fmod(t,6)*262,148+sin(t*4)*28))
		c.draw_texture_rect_region(DRAGON,Rect2(-178,-80,356,158),Rect2(f%2*192,f/2*85,192,85))
	elif id==9:
		for j in 8:
			var u:=fposmod(t*0.53+j*0.24,1)
			var p:=Vector2(1400-1500*u,300-198*sin(u*PI)+j*7)
			seg(p,p+Vector2(64,29*cos(PI*u)),4,Color("ffd982"))
	else:
		var p:=Vector2(640,480)
		glow(p,144,148,Color("ffb057"))
		place_at(p)
		c.draw_texture_rect_region(FIRE,Rect2(-83,-121,166,166),Rect2(int(t*9)%3*32,0,32,32))
	sparks(Vector2(640,438),not night)
	var sample:=clampi(int(t*20),0,maxi(0,mouth_levels.size()-1))
	var voice:=float(mouth_levels[sample])/255.0 if not mouth_levels.is_empty() else 0.0
	for j in 2:
		var side:=1 if j==0 else -1
		var m:=smoothstep(0,2.4,t)
		var walk:=smoothstep(0,0.32,t)*(1-smoothstep(1.95,2.4,t))
		var pos:=Vector2(640-side*(403-217*m),513)
		var talking:=voice if cut==j else 0.0
		actor(pos,side,j==1,217*m,walk,0,0.78 if cut==j else 0.0,talking,0.08*sin(t*3+j) if cut==j else -0.07)
		if id in [2,6,7] and cut==j:
			glow(hand,56,56,Color("9d56fa"))
			gem(hand,13,Color("be96fa"))
	place_at()

const LEVELS=[
"00000000000000000000000000000000000000016affe0bac4ffe78304000000000000000000000000000000000000075e4451ffff69ffffffffffff00fff0b0dd8a1703a5ff7200ffffa2ffffb5ffff0451ccedc4f4ff253479ffffced6cc5991fffffffffc4e75506a481d000000000000000000000000000000000553ffffb4957c1978544a9e68250084f89db8bc009ba2dbd3580600000000000000fffffffe236e55020000000000000000000000000033fc803cffffe2ff0047ffffffffffffb4cfaeffffffe3af705b190000000000000000ffffffa153bcdd00aca7cbffd96c090000000000000000000000",
"0000000066d2ffffffffff99ffffff2856c0ffffff205b9eb9340000000000000000000000000000000000399771c1ffff05c0ffffed4500000000000000000000000300feffd5ffffffff52daffffdd984500000000000000000070135bc0cc9f4952a6b1b8acadd2ffcd180000000000000000000000000000000064ffffa24e06fffffffffffd848e67345671714d6935082e0e000000000000000000000000000000ff5959ffff18f0ffcb3d42ffffffffff9f638c4cffffffffcf2100000000000000000000000000000047ffffffa4ae87aff8ffd7ffffffff34515e865c2b0a00000000000000000000000000",
"0000000000ffff3280ffffffffffffffe523ad9baca201bbffd30000fbffffffe6d3f765454263e2eec28d55472c09000000000000000000000000009dfffff1b4ddfbca97ffffffffff928200a7ffffd99cb5101cdca3630168cae07e06ab000661cad9794101004728000000000000000000000000000000000000b4ffffffffffffdb35000048bfff9d4979482b004ae9ffffffffffeb4d533b2a4a0d00000000000000000000000000000028ffacffffffa751ffffff9effff66ffff25005fe364ffffffff844e74582001000000000000003f8b6d9cf5c5ff750030ffffbd000000000000000000000000000000",
"00000000000000a4f4adbfceb4c5889cfaffffd6b8b9a4bdc0bbc4e3c19c7998bb8c81503900000000000000000000d3e047ffdda367fffff3a6abffb1a2fff28dffffffff9bda98d38b1e000000000000009bffffffd97796506ec1e4b0c0659377e5b876783dc0b78d5f2800000000000000000000000000000000e4ffff00ffffab98ff3e2664ffffff88ffffffffcb9293c0cbcf8fffffd800607680f1ffffffffb87725000000000000000000000000000001ec4200444effffff86656c570f004cffffd8b3b69e0050ddffcc00667a71ce6f8a372db2476b0960b6ffd47e000000000000000000000000000000",
"00000000003afffaffffffffffffd9b7c38f00c7fffbc88d690f000000000000000000000000001078d8ffb6ffffff85ffffffb7dafeffffe71579d3ff441484d38a4a0e00000000000000000000fffffeeeae14bb9bffffffff7888d6c02b80f4ffffd9974affffc59332000000000000000000000000000000000000095effff59366fd1cf21d0ffea450073ffffe79fbdffffffaeffffffff0685fffff6ffffffe46e1b739c68884a0200000000000000000000000000000000b59326f7ffffffb9dcbd8e5700000000000000000000000998ff1763eeffff689678ffffff60ffffdc160000000000000000000000",
"00000000000000000000000078ff5fc3ffffff876d76bae3ac66ffffdbffffd6bed21f94ffc5f9f9defcff6677b5fffff6d0957300050000000000000000000000006affffff5becc9eaffffffffffffffc895c3ccc4bd0038ffa15e80b8ffffa6af8e6d21d059c1f6c08a470700000000000000000000000000000000a2f3ffffffffffff622be3b8ffffffffffffefcff30ffffd67a7ffff3a55777c6bffffffae72ffc93e07000000000000000011b5ff005666005cffffcf89dc009cff0e28ffde925e3a2d87ffffa9b998f1962200d1e4ffffffdd5a340ec2ffff971b374a351a0e010000000000000000000000",
"000000000000000000000029e6d2d2ebf3f165ffffffffbbf133008fffffffccb2c7b08e4104000000000000ffcb016cffffffdab4b7d3ffffea03ffe76161c9be989567d6edcf2f8c63280000000000000000000011705f00baffffffffffffffff73cafffff79e9177654e1c00000000000000000000000000000000e44d2bb9ffe53f9cffffffff76475b5b59ffffff50c6224a05000000000000000085ffffffffffff5afaffd2daffffffbacec4019a5affffe34b6c3202d79ebdf3ffa8b259403d0000000000000011ff887467ccffffffff91ad5f58c36873725ce9fa92272c19000000000000000000000000",
"0000000000000000000000000000000000182b3360ab7f1c3f6c040000000000124e83050200ffffe78f5c718552ffffffea9091b6b7a3bfb8713004000000000000258600ff29fcf1ffffacffffffffffe7ffff011871e6ffffffffffffd3ffffffec467057e1ffffffda090000000000000000000000000000000000ffffffffffffe4370000000000000000000000000019ffffff1100ee7d005490ceffffb12e5304819fc7daa3791f837672867b8057075bffff98498c8081ffffffe0b67d378d63110000000000000000000965a32a00fff589539a4d00efe7ffffffffffffff4c000000000000000000000000",
"000000000000a0ffffffffbf215af5ffffffa43c3e99d3fcffbc643d0e0000000000000000000000242ebbffff930038e2ffffdec2e9ffc41275ffcf1f0034d4ffffffffffffffffc0ffffcfe5ffffffed5d2b412b0300000000000000000099d5fffffffffde5dfd6a62e040000000000000000000000000000000000ffff0083ff81612b09adfff20a1b62a5b5bdffffc104533931010000000000000000000000ffffd30053d52a00f1ffff00689ca6c48025000000000000000000000000000075ffffffffffffff7c5e824fffffff9cffe97f93ffffffffffff3831548e50803d2c000000000000000000000000",
"00000000000000000000000090ffe756fffffff5ffffff5e07000000b1ff6a000012ffffff3e00176cb2ffff625a96f3cc9c814d501e14000000000000000000000000000000000000b4ffffcc6affffffffb8aeffffffff7a241b13e5d7f3cadca200abffdd8f708d81514c4d1200000000000000000000000000000000b9fffffffff4adffff00a1ffffc4ffffffff0effffffff3c61eeffff607082ffff77b2a9ff45000000000000000000000069ffffffff0f3dff9ba2baffffffee4b1c3b48246f8c0075d101b5cc001ded662fa04432a7502dbbebb86b0064a53b49796d2e3000081100000000000000000000",
"000000000000000000000000000000000000000043affd71359296cbffffce1000a3ffff293d66e5f0d0a32b71ffffffb54b87bf0072ffffff6c8792f3ffffff7336000000000000000000000000002be4fffffff3bdd0ffffffffffe573d6ffffcb68ffffc941574e080000000000000000000000000000000000000bffffffffff159be380757b46ffffee544eff6d0024fffffff6d5e2696060e5ffffffffffffffb71b000000000000000000000000459c5bffc614dcfff9bb8dbf9f07624f93ffffff756b1a4880ff9a4c14ad65f4e3ffff778453730040ffffe0e9b7460282716a370000000000000000000000",
"00000000000000000000000000003277ffffffff92ffffffffea98ff5616e0ffffffffff5cacffa500ffffffffeba0a4e0ca169ec1bfffff7000000000000000000000000000000df2ffff1e2900ffffffd8c6a1e7ffffffe5a66f8f2996ffffffffe6778090fff9610d0000000000000000000000000000000000000000000000419045ffffffff50000000deffff0e8cd69766dbb4aea9d941ddffba1855120ce3e6ffffffd63c0c00000000000000000000000000000000fcd12b0073ffffbd006ac23b0044ff48ffff3644209fffe9b41c000000fee6b0ffffffffffffff657850471c0000000000000000000000",
"000000000000000000005cffffb856e4ff9fff313dccffff14d8ffd7d8ffffffb2220000000000000000000000000000b2ff61ffffa192323bffffffa50b0000000000000000000000000061d3ffff03ffdf00f7ffffad68fffffffb8bffc5ebe5cde5fffffccab8446f83550b000000000000000000000000000000bdffffff7fddffffffee1700000000000000000000000000090000ffffffffffffff8a04000000000000000000000000ffffffffff47ac79e36d23000000000000000000ffffffff78cdb5551a00000000000000cbffffffb1fffffff7d2ff488274ff9effffffcb230000000000000000000000",
"00000000000000000000000000000000000000000000000000000000000000004fee4e7bc98dffff0affad2bb4ffffff91c7fffffffffffffff0d7d3ffffbb3b000000000000000000000000004560ffffff87c8e21ed5b46671ffffffff93ffffe115447c62ffffffe459150000000000000000000000000000000000000024e4ff3800ffffffffffffa000acff1100ffffaa2f00ffff3cf7acffff970000fb923bffffffa11d008f525b0000000000000000000000000000ffffffff1be4ffaa1e00000000ffdf6dbe501c2fc86b2119003aabf0f5953b3e882e31bfffac00bf95ad57280000000000000000000000",
"0000000000000c726effffffda8d6a5347453901000000000000000000000000000000759693ffffffffff2490bdff88858affffffffff9268a7fffff3ffff4341b7bf4dd6ffff63515a5a0d0000000000000000000000000000007ac8ffeee9b2838e0c00b9ffffffba6d3e0c00000000000000000000000000000000a6ffb50024ffffecff584362bcffffffffffd5ea2c686569976c3633ffff9a74fffff05472532272d3003a003990890032ffffc5afead75d103525000000000000000000000000efa3120011c8ffff793c00cec2620b528fe5ffdbdf66bcffffffffffffff6344250000000000000000000000",
]
