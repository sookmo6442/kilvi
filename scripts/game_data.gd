class_name GameData
extends RefCounted
## 밸런스 수치와 이름을 한곳에 모아 둔 데이터. 숫자는 여기서만 고치면 된다.

const RUN_LENGTH := 1200.0 # 한 판 길이(초). 이때 최종 보스가 나오고, 잡으면 클리어.
const MAX_WEAPONS := 6
const MAX_PASSIVES := 6
const VERSION := "0.26.10"
const MAX_ENEMIES := 500

## 타격감 (scripts/juice.gd). 흔들림 세기는 0~1.
const JUICE := {
	"hitstop_scale": 0.03,   # 멈칫 중 게임 속도
	"hitstop_shake": 4.0,    # 멈칫 길이(초) × 이 값 = 같이 오는 흔들림
	"shake_max": 9.0,        # 흔들림 1일 때 최대 픽셀
	"shake_decay": 2.6,      # 흔들림이 1초에 줄어드는 양
	"flash_time": 0.09,      # 맞은 적이 하얗게 번쩍이는 시간
	"squash": 0.35,          # 맞은 적이 찌그러지는 정도
	"knock_mult": 1.25,      # 모든 넉백 배율
	"knock_friction": 750.0, # 넉백이 1초에 줄어드는 속도(낮을수록 멀리 밀린다)
	"strong_knock": 150.0,   # 이보다 센 넉백은 큰 불티
	"crit_shake": 0.14,
	"boss_hit_shake": 0.08,
	"big_kill_stop": 0.05,   # 큰 적(엘리트·거북·표적) 처치 멈칫
	"big_kill_shake": 0.28,
	"melee_stop": 0.055,     # 체술로 벨 때 멈칫 (할로우 나이트 0.065)
	"melee_gap": 0.26,       # 체술 멈칫·반동·흔들림 최소 간격 (한 번 휘두르기)
	"melee_kill_bonus": 0.025, # 체술로 처치하면 멈칫 추가
	"melee_shake": 0.24,
	"melee_kill_shake": 0.36,
	"melee_kick": 5.0,       # 때린 쪽으로 화면이 툭 밀리는 픽셀
	"recoil_speed": 170.0,   # 체술 반동: 때린 반대쪽으로 밀려나는 속도
	"recoil_friction": 1400.0, # 반동이 줄어드는 속도 (약 0.12초)
	"recoil_range": 90.0,    # 킬비 가까이 맞힐 때만 반동 (분신이 멀리서 벤 건 제외)
	"hurt_stop": 0.1,        # 킬비가 맞을 때 멈칫
	"hurt_shake": 0.55,
	"max_sparks": 22,        # 화면에 동시에 뜨는 불티 수
	"max_bursts": 22,        # 화면에 동시에 뜨는 처치 터짐 수
	"max_splats": 30,        # 바닥에 동시에 남는 잉크 얼룩 수
}

## 갈래: 체술(쿠나이를 쥐고 베기), 비술(닌자 도구), 인술(속성 술법).
## 지금은 레벨업 카드에 갈래를 표시만 한다. 숙련도·마스터는 다음 단계.
const SCHOOLS := {
	"체술": Color(1.0, 0.62, 0.1),
	"비술": Color(0.45, 0.85, 0.4),
	"인술": Color(0.45, 0.75, 1.0),
}

const WEAPONS := {
	"kunai": {"name": "쿠나이", "school": "비술", "desc": "기본 공격 강화. 가장 가까운 적에게 던지는 쿠나이의 피해가 오르고, 레벨마다 한 자루씩 늘어난다. 적을 꿰뚫는다.", "max_level": 8},
	"pierce": {"name": "관통 쿠나이", "school": "비술", "desc": "바라보는 방향으로 큰 쿠나이를 던진다. 모든 적을 꿰뚫고 멀리 날아간다.", "max_level": 8},
	"shuriken": {"name": "귀환 표창", "school": "비술", "desc": "가까운 적 쪽으로 큰 표창을 던진다. 모든 적을 꿰뚫으며 날아갔다가 킬비에게 되돌아와서, 갈 때와 올 때 두 번 맞힌다. 레벨마다 한 장씩 늘어 사방으로 퍼진다.", "max_level": 8},
	"smoke": {"name": "연막 저격장", "school": "비술", "desc": "발밑에 연기를 남긴다. 연기 속 적은 느려지고, 비술 투사체가 연기 속 적을 꿰뚫을 때는 관통 횟수가 줄지 않는다.", "max_level": 8},
	"bomb": {"name": "기폭수리검", "school": "비술", "desc": "아무 방향으로 날아가며 적을 꿰뚫고 지나가다, 마지막 적에게 박혀 2초 뒤 폭발한다. 레벨이 오를수록 폭발이 세지고 커진다.", "max_level": 8},
	"gale": {"name": "질풍", "school": "체술", "desc": "[대시 강화] 대시가 지나간 길의 적을 베고, 끝에서 초승달 검기를 휘두른다. 레벨마다 대시가 길어지고 검기가 하나씩 늘어나며, 3·6레벨에 대시를 한 번 더 연달아 쓸 수 있다.", "max_level": 8},
	"burst": {"name": "잔영 폭발", "school": "체술", "desc": "[대시 강화] 대시가 끝나면 도착한 자리가 터진다. 맞고 살아남은 적에게 표식. 2레벨부터 레벨마다 지나온 잔영이 하나씩 더 터진다.", "max_level": 8},
	"clone": {"name": "분신 돌격", "school": "체술", "desc": "[대시 강화] 대시할 때 그림자 분신이 양옆에서 같이 돌진해, 도착한 자리에서 함께 벤다. 4·7레벨에 분신 +1.", "max_level": 8},
	"counter": {"name": "받아치기", "school": "체술", "desc": "[방어] 맞는 순간 공격을 흘려 피해를 막고 주위를 한 바퀴 벤다. 벤 적에게 표식, 대시가 바로 찬다. 5레벨부터 주변 탄도 지운다.", "max_level": 8},
	"flurry": {"name": "난무", "school": "체술", "desc": "[근접] 가까이 붙은 적을 자동으로 3연속 벤다. 마지막 타는 크게 한 바퀴. 멀면 나가지 않는다. 4레벨부터 5연속, 8레벨은 마지막 타에 충격파.", "max_level": 8},
	"fire": {"name": "화둔", "school": "인술", "desc": "가장 가까운 적에게 불덩이를 쏜다. 맞으면 터지고 주변 적이 불탄다. 4레벨: 터진 자리에 불길이 남는다. 8레벨: 불덩이가 세 갈래로 나뉘어 또 터진다.", "max_level": 8},
	"water": {"name": "수둔", "school": "인술", "desc": "적을 따라가는 물 유도탄. 맞으면 물이 튀어 주변 적까지 느려지고 젖는다. 4레벨: 물보라가 크게. 8레벨: 쏠 때마다 킬비 둘레로 파도가 퍼진다.", "max_level": 8},
	"wood": {"name": "목둔", "school": "인술", "desc": "근처 적 밑에서 덩굴이 솟아 잠시 묶는다. 젖은 적에겐 크게 자라고, 화둔이 닿으면 불이 번진다. 4레벨: 덩굴이 세 곳에 줄지어 솟는다. 8레벨: 거대한 나무가 솟아 넓게 묶는다.", "max_level": 8},
	"thunder": {"name": "뇌둔", "school": "인술", "desc": "랜덤한 적에게 번개가 떨어진다. 젖은 적을 먼저 노리고, 주변 젖은 적에게도 튄다. 4레벨: 떨어진 자리에 전기장. 8레벨: 번개가 비처럼 쏟아진다.", "max_level": 8},
	"wind": {"name": "풍둔", "school": "인술", "desc": "바라보는 방향으로 회오리를 날린다. 천천히 나아가며 주변 적을 빨아들이고, 끝에서 터진다. 4레벨: 회오리 둘. 8레벨: 거대 회오리.", "max_level": 8},
}

## 조합: 같이 들면 서로 강해지는 기술. 레벨업 카드에서 이미 든 짝이 있으면 "조합" 표시가 붙고 더 자주 나온다.
## 인술: 수+뇌 감전, 수+목 성장, 화+목 들불. 체술: 셋 모두 한 번의 대시에 이어진다.
## 비술: 도구끼리 맞물린다. 관통+기폭 도화선, 쿠나이+관통 표식 사냥, 연기+쿠나이 연막 저격.
## 시작 무기 쿠나이와의 조합은 카드 표시만 하고 가중치는 올리지 않는다(누구나 쿠나이가 있으니까).
const COMBOS := {
	"kunai": ["pierce", "smoke"],
	"pierce": ["kunai", "bomb"],
	"bomb": ["pierce", "shuriken"],
	"shuriken": ["bomb"],
	"smoke": ["kunai"],
	"water": ["thunder", "wood"],
	"thunder": ["water", "wind"],
	"wind": ["fire", "thunder"],
	"wood": ["water", "fire"],
	"fire": ["wood", "wind"],
	"gale": ["burst", "clone", "flurry"],
	"burst": ["gale", "clone", "counter"],
	"clone": ["gale", "burst"],
	"counter": ["burst", "flurry"],
	"flurry": ["gale", "counter"],
}

## ESC 화면의 조합 칸에 보이는 이름과 효과. 두 기술을 모두 들면 켜진다.
const COMBO_LIST := [
	{"name": "감전", "parts": "수둔+뇌둔", "pair": ["water", "thunder"], "desc": "젖은 적에게 번개가 연쇄"},
	{"name": "성장", "parts": "수둔+목둔", "pair": ["water", "wood"], "desc": "젖은 적 밑 덩굴이 크게"},
	{"name": "들불", "parts": "화둔+목둔", "pair": ["fire", "wood"], "desc": "덩굴을 타고 불이 번짐"},
	{"name": "불회오리", "parts": "풍둔+화둔", "pair": ["wind", "fire"], "desc": "회오리에 빨려든 적이 불탐"},
	{"name": "뇌운", "parts": "풍둔+뇌둔", "pair": ["wind", "thunder"], "desc": "회오리 안 적에게 번개"},
	{"name": "베고 터뜨리기", "parts": "질풍+잔영", "pair": ["gale", "burst"], "desc": "벤 길 끝이 터짐"},
	{"name": "함께 베기", "parts": "질풍+분신 돌격", "pair": ["gale", "clone"], "desc": "분신도 지나간 길을 벰"},
	{"name": "세 곳 폭발", "parts": "잔영+분신 돌격", "pair": ["burst", "clone"], "desc": "분신 도착점도 터짐"},
	{"name": "난무 돌입", "parts": "질풍+난무", "pair": ["gale", "flurry"], "desc": "대시가 끝나면 난무가 바로"},
	{"name": "반격 폭발", "parts": "받아치기+잔영", "pair": ["counter", "burst"], "desc": "받아친 자리가 터짐"},
	{"name": "반격 난무", "parts": "받아치기+난무", "pair": ["counter", "flurry"], "desc": "받아친 뒤 난무가 한 번에"},
	{"name": "도화선", "parts": "관통 쿠나이+기폭", "pair": ["pierce", "bomb"], "desc": "꿰뚫린 기폭수리검이 바로 터짐"},
	{"name": "표식 사냥", "parts": "쿠나이+관통 쿠나이", "pair": ["kunai", "pierce"], "desc": "표식 있는 적에 표식 +1"},
	{"name": "연막 저격", "parts": "연막 저격장+쿠나이", "pair": ["smoke", "kunai"], "desc": "연기 속 적에게 쿠나이 2배"},
	{"name": "귀환 연쇄", "parts": "귀환 표창+기폭", "pair": ["shuriken", "bomb"], "desc": "표창이 박힌 기폭수리검을 바로 터뜨림"},
]

## 레벨업 카드 가중치. 기본 1에서 아래 배율을 곱한다.
const CARD_WEIGHT := {
	"owned_weapon": 2.5,   # 이미 든 기술의 레벨업
	"combo": 3.0,          # 이미 든 기술과 조합되는 새 기술
	"same_school": 2.0,    # 이미 든 기술(시작 쿠나이 제외)과 같은 갈래의 새 기술
	"owned_passive": 1.5,  # 이미 든 패시브의 레벨업
}

## 첫 레벨업: 갈래마다 새 기술 하나씩(무작위) 3장을 보여 주고 하나를 고른다. 시작 무기는 쿠나이.
const FIRST_PICK_SCHOOLS := ["체술", "비술", "인술"]

## 체술 숙련: 체술 기술을 하나라도 들고 있으면, 킬비 BODY_NEAR_KILL 거리 안에서 적이 죽을 때마다
## 대시 쿨타임이 BODY_KILL_DASH_REFUND초 바로 찬다 (파고들수록 대시를 자주 쓴다)
const BODY_NEAR_KILL := 70.0
const BODY_KILL_DASH_REFUND := 0.15
const BODY_REFUND_MAX := 0.5 # 한 번 충전되는 동안 숙련으로 줄일 수 있는 최대 비율 (무한 대시 방지)
const BODY_TECHS := ["gale", "burst", "clone", "counter", "flurry"]

## 기세: 체술로 적을 맞힐 때마다 1 쌓인다(최대 MOMENTUM_MAX). 한 단계마다 체술 피해 +MOMENTUM_DMG.
## MOMENTUM_TIME초 동안 못 맞히면 사라진다. 머리 위 대시 바 아래 불꽃 점으로 보인다.
const MOMENTUM_MAX := 5
const MOMENTUM_DMG := 0.1
const MOMENTUM_TIME := 2.0

## 비술 숙련: 비술 기술 레벨 합 PIERCE_PER_SECRET_LV마다 비술 투사체(쿠나이·기폭수리검) 관통 +1 (최대 +PIERCE_MAX_BONUS)
const PIERCE_PER_SECRET_LV := 3
const PIERCE_MAX_BONUS := 4
const SECRET_TECHS := ["kunai", "shuriken", "smoke", "bomb", "pierce"]

## 인술 숙련: 인술 기술 레벨 합 NINJA_PER_LV마다 인술 범위(폭발·물보라·덩굴·번개·회오리) +NINJA_AREA_STEP (최대 +NINJA_AREA_MAX)
const NINJA_PER_LV := 3
const NINJA_AREA_STEP := 0.05
const NINJA_AREA_MAX := 0.25
const NINJA_TECHS := ["fire", "water", "wood", "thunder", "wind"]
## 인술 4레벨 모양 변화 수치
const FIRE_PATCH := {"time": 1.5, "dps_mult": 1.0} # 화둔 4: 불길 (불탐 피해 배율)
const THUNDER_FIELD := {"time": 1.5, "dmg_mult": 0.25, "tick": 0.3} # 뇌둔 4: 전기장 (0.3초마다 번개 피해의 25%)

## 패시브: 갈래가 없다. 어느 빌드에나 쓰이는 능력치만 올린다. 카드에는 PASSIVE_TAG로 표시.
## 효과 수치는 PASSIVE_STATS[id] (1레벨당). 짝 패시브(진화 재료)는 EVOLUTIONS 참고.
const PASSIVE_TAG := "패시브"
const PASSIVE_COLOR := Color(0.72, 0.72, 0.72)
## 한 번의 레벨업 카드 3장 중 패시브는 최대 이만큼 (기술 칸이 다 차면 제한 없음)
const PASSIVE_CARD_MAX := 1
const PASSIVES := {
	"charm": {"name": "주황 부적", "desc": "공격력 +10%  (기폭수리검 진화 재료)", "max_level": 5},
	"legs": {"name": "단련된 다리", "desc": "이동 속도 +8%  (관통 쿠나이 진화 재료)", "max_level": 5},
	"fur": {"name": "검은 털", "desc": "공격 범위 +10%. 쿠나이·표창·베기가 커진다.  (표창 진화 재료)", "max_level": 5},
	"collar": {"name": "스파이크 목걸이", "desc": "지속시간 +15%. 불탐·젖음·덩굴과 연기가 오래 남는다.  (연기탄 진화 재료)", "max_level": 5},
	"wraps": {"name": "손목 붕대", "desc": "투사체 +1  (쿠나이 진화 재료)", "max_level": 3},
	"ears": {"name": "긴 귀", "desc": "획득 범위 +25%", "max_level": 5},
	"pouch": {"name": "당근 주머니", "desc": "최대 체력 +20 (얻는 즉시 그만큼 회복)", "max_level": 5},
	"hide": {"name": "두꺼운 가죽", "desc": "받는 피해 -6%", "max_level": 5},
	"moon": {"name": "달빛 염주", "desc": "모든 쿨타임 -6% (기술·대시·특수 스킬)", "max_level": 5},
	"clover": {"name": "네잎클로버", "desc": "경험치 +8%, 치명타 확률 +3% (치명타는 피해 2배)", "max_level": 5},
}

## 패시브 1레벨당 오르는 값
const PASSIVE_STATS := {
	"charm": 0.10, "legs": 0.08, "fur": 0.10, "collar": 0.15, "wraps": 1, "ears": 0.25,
	"pouch": 20.0, "hide": 0.06, "moon": 0.06, "clover_xp": 0.08, "clover_crit": 0.03,
}

## 모든 기술 공통: 레벨이 오를 때마다 투사체 +1, 크기 +SIZE_PER_LEVEL(10%).
## 크기 배율 = 1 + SIZE_PER_LEVEL * (레벨 - 1). 그래서 아래 TECH의 크기 값에는 _lv를 두지 않는다.
const SIZE_PER_LEVEL := 0.1

## 체술·인술 수치. 레벨 l에서 값 = base + per_level * (l - 1)
const TECH := {
	"gale": {"damage": 28.0, "damage_lv": 10.0, "dash_mult": 1.15, "dash_mult_lv": 0.1, "crescent": 32.0},
	"burst": {"damage": 40.0, "damage_lv": 15.0, "radius": 46.0},
	# 분신 돌격: 대시할 때 분신이 side만큼 옆에서 같이 돌진하고, 도착점에서 radius 범위를 벤다
	"clone": {"damage": 34.0, "damage_lv": 12.0, "radius": 34.0, "side": 22.0},
	# 난무: range 안에 적이 있으면 hits번 연속 베기(interval초 간격). 마지막 타는 finisher 반경으로 한 바퀴
	"flurry": {"damage": 13.0, "damage_lv": 4.5, "cooldown": 1.0, "cooldown_lv": -0.05, "range": 58.0, "radius": 32.0, "finisher": 50.0, "interval": 0.11},
	# 귀환 표창: reach까지 날아갔다가 돌아온다(한 바퀴에 time초)
	"shuriken": {"damage": 9.0, "damage_lv": 3.5, "cooldown": 1.7, "cooldown_lv": -0.06, "reach": 150.0, "time": 1.0},
	# 받아치기: 맞는 순간 피해를 막고 주위를 벤다. cooldown초마다 한 번
	"counter": {"damage": 36.0, "damage_lv": 12.0, "radius": 44.0, "cooldown": 7.0, "cooldown_lv": -0.4},
	# 관통 쿠나이: 바라보는 방향, 무한 관통. spread는 여러 자루일 때 사이 각도
	"pierce": {"damage": 12.0, "damage_lv": 5.0, "cooldown": 1.5, "cooldown_lv": -0.06, "speed": 420.0, "life": 1.1, "size": 1.6, "spread": 0.12},
	"fire": {"damage": 16.0, "damage_lv": 6.0, "blast": 28.0, "cooldown": 1.8, "cooldown_lv": -0.06, "speed": 210.0, "burn_time": 3.0, "burn_dps": 4.0, "burn_dps_lv": 1.5},
	"water": {"damage": 7.0, "damage_lv": 3.0, "cooldown": 1.4, "cooldown_lv": -0.05, "speed": 170.0, "wet_time": 3.0, "slow_time": 1.5, "splash": 26.0},
	"wood": {"damage": 8.0, "damage_lv": 3.0, "cooldown": 2.4, "cooldown_lv": -0.1, "radius": 18.0, "root_time": 1.5, "root_time_lv": 0.1, "patch_time": 3.0},
	# 풍둔: 회오리. speed로 life초 나아가며 radius*pull 안 적을 끌어당기고, radius 안 적에게 tick초마다 피해. 끝에서 radius*1.5 폭발(damage*3)
	"wind": {"damage": 5.0, "damage_lv": 2.0, "cooldown": 3.2, "cooldown_lv": -0.15, "speed": 70.0, "life": 2.4, "radius": 22.0, "pull": 2.4, "pull_force": 90.0, "tick": 0.25},
	"thunder": {"damage": 22.0, "damage_lv": 8.0, "cooldown": 2.4, "cooldown_lv": -0.1, "radius": 16.0, "warn": 0.35, "chain_range": 80.0, "chain_max": 4, "chain_mult": 0.7},
}

## 진화: 무기가 최대 레벨이고 짝 패시브를 1레벨 이상 갖고 있으면
## 다음 보물 상자에서 진화한다.
const EVOLUTIONS := {
	"kunai": {"passive": "wraps", "name": "쿠나이 폭풍", "desc": "조준 사격과 함께 사방으로 쿠나이를 퍼붓는다."},
	"shuriken": {"passive": "fur", "name": "만월 표창", "desc": "표창이 크게 자라고, 되돌아서는 자리에서 작은 표창 여섯 장을 사방에 뿌린다."},
	"smoke": {"passive": "collar", "name": "그림자 안개", "desc": "킬비를 따라다니는 안개가 적에게 표식을 새긴다."},
	"pierce": {"passive": "legs", "name": "유성 쿠나이", "desc": "적을 꿰뚫을 때마다 피해가 10%씩 커지고, 날아간 끝에서 한 번 되돌아온다."},
	"bomb": {"passive": "charm", "name": "연쇄 폭뢰", "desc": "폭발이 둘레에 작은 폭발 셋을 잇따라 일으킨다."},
}

## 특수 스킬: 판 시작 전에 1개만 골라 들고 간다.
const SKILLS := {
	"flash": {"name": "섬광 베기", "key": "Q", "cooldown": 6.0,
		"desc": "바라보는 방향으로 돌진하며 초승달 검기를 날린다. 검기는 적을 관통하고, 표식이 있는 적은 즉시 처형한다."},
	"clones": {"name": "검은토끼 분신술", "key": "Q", "cooldown": 18.0,
		"desc": "분신 2마리가 사방으로 흩어져 달려가 자폭한다. 폭발은 적을 멀리 밀쳐내고 1초 기절시킨다. 강화할 때마다 분신이 배로 는다."},
	"log": {"name": "통나무 둔갑", "key": "자동", "cooldown": 25.0,
		"desc": "맞는 순간 통나무를 남기고 빈자리로 이동. 통나무는 적을 2초간 모은 뒤 터진다."},
	# 마을에서 배우는 스킬(나중에). village가 true면 판 시작 선택지에 안 나온다.
	"stealth": {"name": "그림자 은신", "key": "Q", "cooldown": 20.0, "village": true,
		"desc": "2초간 사라진다. 적은 마지막 자리로 몰리고, 은신 후 첫 쿠나이는 3배 치명타."},
}

## 특수 스킬 강화: 중간 보스를 잡으면 비전서가 떨어지고, 주우면 한 단계 오른다(최대 SKILL_MAX_LEVEL).
## 단계마다 쿨타임 -SKILL_CD_CUT_PER_LV 비율. SKILL_UPGRADES[id][lv]는 그 단계에서 바뀌는 점.
const SKILL_MAX_LEVEL := 4
const SKILL_CD_CUT_PER_LV := 0.1
const SKILL_UPGRADES := {
	"flash": {2: "검기가 두 갈래로", 3: "돌진한 길에 잔상 베기", 4: "월광: 큰 초승달 셋과 화면 섬광"},
	"clones": {2: "분신 4마리", 3: "분신 8마리", 4: "분신 16마리가 한꺼번에 터진다"},
	"log": {2: "통나무 2개, 폭발 범위 증가", 3: "폭발 범위 증가, 불이 붙는다", 4: "폭발 범위 증가, 하늘에서 거대 통나무가 떨어진다"},
	"stealth": {2: "은신 시간 증가", 3: "은신 시간 증가", 4: "은신 시간 증가"},
}

## 검은토끼 분신술 수치. fuse초 뒤(또는 적에 닿으면) 자폭, radius 범위에 damage. dmg_mult[lv]는 분신 하나의 피해 배율(분신이 배로 늘어도 총합이 너무 커지지 않게).
const CLONES := {"fuse": 1.0, "speed": 200.0, "damage": 40.0, "radius": 40.0, "stun": 1.0, "push": 420.0,
	"dmg_mult": [1.0, 1.0, 0.8, 0.65, 0.5]}

## 통나무 둔갑 수치. 폭발 반경 = blast_radius * radius_mult[단계] (단계가 오를 때마다 커진다)
const LOG := {"life": 2.0, "blast_radius": 56.0, "radius_mult": [1.0, 1.0, 1.3, 1.65, 2.1]}

## 섬광 베기 수치
const FLASH := {"dash_distance": 90.0, "dash_time": 0.14, "damage": 25.0, "boss_marks": 2,
	"wave_speed": 480.0, "wave_life": 0.45, "wave_radius": 22.0}

const ENEMIES := {
	"wisp": {"name": "도깨비불", "hp": 4.0, "speed": 60.0, "damage": 5.0, "radius": 7.0, "xp": 1,
		"color": Color(0.55, 0.8, 1.0), "behavior": "chase"},
	"fox": {"name": "여우 자객", "hp": 14.0, "speed": 66.0, "damage": 8.0, "radius": 9.0, "xp": 2,
		"color": Color(0.95, 0.5, 0.2), "behavior": "charge"},
	"crow": {"name": "급강하 까마귀", "hp": 12.0, "speed": 54.0, "damage": 6.0, "radius": 8.0, "xp": 3,
		"color": Color(0.2, 0.2, 0.28), "behavior": "swoop"},
	"turtle": {"name": "돌 거북", "hp": 70.0, "speed": 30.0, "damage": 12.0, "radius": 12.0, "xp": 6,
		"color": Color(0.5, 0.55, 0.5), "behavior": "tank"},
	"bat": {"name": "박쥐", "hp": 6.0, "speed": 100.0, "damage": 5.0, "radius": 6.0, "xp": 2,
		"color": Color(0.35, 0.2, 0.4), "behavior": "swarm"},
	"imp": {"name": "작은 도깨비", "hp": 22.0, "speed": 54.0, "damage": 9.0, "radius": 9.0, "xp": 3,
		"color": Color(0.75, 0.3, 0.3), "behavior": "chase", "split": "wisp"},
	"ninja": {"name": "그림자 닌자", "hp": 30.0, "speed": 66.0, "damage": 10.0, "radius": 8.0, "xp": 5,
		"color": Color(0.12, 0.12, 0.16), "behavior": "ninja"},
}

## 뱀서식 웨이브. [시작 초, 최소 마릿수, 간격(초), 간격마다 나오는 수].
## 살아 있는 적이 최소 마릿수보다 적으면 곧바로 채우고, 그 위로는 간격마다 조금씩 더 나온다.
## 그래서 많이 잡을수록 더 빨리 다시 몰려온다. 보스전 중에는 최소 마릿수가 절반.
const WAVES := [
	[0.0, 15, 0.5, 1],
	[60.0, 30, 0.5, 2],
	[120.0, 45, 0.5, 2],
	[180.0, 60, 0.5, 3],
	[240.0, 75, 0.5, 3],
	[300.0, 90, 0.5, 4],
	[420.0, 110, 0.5, 5],
	[600.0, 140, 0.5, 6],
	[900.0, 230, 0.5, 9],
	[1200.0, 300, 0.5, 12],
]
## 후반 잡몹 체력 추가 성장: LATE_HP_START초부터 LATE_HP_PER초마다 +1배 (main._hp_mult)
const LATE_HP_START := 600.0
const LATE_HP_PER := 150.0
const WAVE_FILL_PER_FRAME := 6 # 최소 마릿수를 채울 때 한 프레임에 최대 몇 마리

## 잡몹 돌진(잡몹은 탄을 쏘지 않는다. 탄막은 보스만). trigger 거리 안에서 interval초마다
## windup초 동안 멈춰 붉은 예고선을 보여 준 뒤 dash_len px를 dash_time초에 돌진, recover초 물러난다.
const ENEMY_DASH := {
	"swoop": {"trigger": 240.0, "interval": [2.6, 3.4], "windup": 0.55, "dash_len": 230.0, "dash_time": 0.45, "recover": 0.7},
	"ninja": {"trigger": 320.0, "interval": [2.8, 3.6], "windup": 0.35, "dash_len": 150.0, "dash_time": 0.18, "recover": 0.3},
}

## 시간대별 등장 비율. [시작 초, {적: 가중치}] — 해당 시각 이후 가장 마지막 항목을 쓴다.
const SPAWN_TABLE := [
	[0.0, {"wisp": 1.0}],
	[60.0, {"wisp": 0.75, "bat": 0.25}],
	[120.0, {"wisp": 0.5, "bat": 0.25, "fox": 0.25}],
	[210.0, {"wisp": 0.35, "bat": 0.2, "fox": 0.25, "imp": 0.2}],
	[300.0, {"wisp": 0.3, "bat": 0.2, "fox": 0.2, "imp": 0.15, "crow": 0.15}],
	[420.0, {"wisp": 0.25, "bat": 0.15, "fox": 0.2, "imp": 0.15, "crow": 0.15, "ninja": 0.1}],
	[600.0, {"wisp": 0.2, "bat": 0.15, "fox": 0.15, "imp": 0.15, "crow": 0.15, "ninja": 0.1, "turtle": 0.1}],
	[900.0, {"wisp": 0.15, "bat": 0.15, "fox": 0.15, "imp": 0.15, "crow": 0.15, "ninja": 0.15, "turtle": 0.1}],
]

## 특수 아이템: 땅에 떨어지고 밟으면 바로 발동. drop은 일반 적 처치 시 확률(합계 약 0.3%).
const ITEMS := {
	"bell": {"name": "모우의 방울", "desc": "경험치 보석을 전부 끌어온다", "color": Color(1.0, 0.8, 0.25), "drop": 0.0005},
	"charm": {"name": "이오나의 정화 부적", "desc": "화면 안 적을 쓸어버린다", "color": Color(0.7, 0.4, 1.0), "drop": 0.0005},
	"sand": {"name": "달빛 모래", "desc": "5초 동안 적이 멈춘다", "color": Color(0.55, 0.75, 1.0), "drop": 0.0005},
	"carrot": {"name": "당근", "desc": "체력 30 회복", "color": Color(1.0, 0.55, 0.15), "drop": 0.0015},
	# 중간 보스 보상. 특수 스킬 한 단계 강화. 무작위로는 안 나온다
	"scroll": {"name": "비전서", "desc": "특수 스킬 한 단계 강화", "color": Color(1.0, 0.85, 0.3), "drop": 0.0, "boss_only": true},
}
const SAND_TIME := 5.0
const CARROT_HEAL := 30.0

## 임무: 처음 MISSION_FIRST초, 그 뒤 MISSION_INTERVAL초마다 하나씩 랜덤(보스전 중에는 쉰다).
## time은 제한 시간. hard면 보상으로 보물 상자와 특수 아이템을 둘 다 준다.
const MISSION_FIRST := 45.0
const MISSION_INTERVAL := 90.0
const MISSIONS := {
	"target": {"name": "표적 암살", "time": 30.0, "hard": false},
	"no_hit": {"name": "무피격", "time": 30.0, "hard": false},
	# 봉인 부적 회수: 사방에 흩어진 부적 count장을 제한 시간 안에 모두 줍는다(킬비 주변 dist 거리)
	"talisman": {"name": "봉인 부적 회수", "time": 40.0, "hard": true, "count": 4, "dist": [220.0, 380.0], "pickup": 18.0},
}

## 보스. time초에 등장. mark_limit만큼 표식이 쌓이면 그로기.
const BOSSES := [
	{"id": "big_goblin", "time": 120.0, "name": "큰 도깨비", "hp": 330.0, "speed": 32.0, "damage": 15.0,
		"radius": 18.0, "mark_limit": 12, "color": Color(0.85, 0.3, 0.3)},
	{"id": "gumiho", "time": 420.0, "name": "구미호", "hp": 750.0, "speed": 42.0, "damage": 18.0,
		"radius": 16.0, "mark_limit": 16, "color": Color(1.0, 0.85, 0.6)},
	{"id": "great_crow", "time": 720.0, "name": "대까마귀", "hp": 1500.0, "speed": 55.0, "damage": 20.0,
		"radius": 18.0, "mark_limit": 20, "color": Color(0.15, 0.12, 0.2)},
	{"id": "moon_hunter", "time": 1200.0, "name": "달의 사냥꾼", "hp": 4500.0, "speed": 70.0, "damage": 25.0,
		"radius": 14.0, "mark_limit": 25, "color": Color(0.9, 0.9, 1.0), "final": true},
]

## 보스 1:1 결투 (시험). 이 보스가 나오면 잡몹과 시계가 멈추고 보스와 1:1이 된다.
## 결투 중에는 패링 버튼(F / 마우스 오른쪽)이 켜진다. 보스를 잡으면 원래대로.
const DUEL_BOSSES := ["gumiho"]

## 패링. 공격이 닿기 window초 전부터 누르면 막는다(닿은 뒤 late초 안에 눌러도 막는다).
## 헛누르면 lockout초 동안 다시 못 누른다(연타 방지). 막으면 바로 다시 누를 수 있다.
## 패링 한 번에 체간(보스 표식 바) posture칸. 결투 중에는 쿠나이 표식이 쌓이지 않고 패링으로만 쌓인다.
## 체간이 다 차면 그로기 + 인살(deathblow: 최대 체력의 몇 %, 그로기 중이라 2배로 들어간다).
const PARRY := {
	"window": 0.25, "late": 0.08, "lockout": 0.35,
	"posture": 3, "deathblow": 0.06,
	"executions": 2,      # 그로기를 이만큼 내면 처형(즉시 처치). 보스 머리 위 붉은 점으로 보인다
	"reach": 70.0,        # 할퀴기가 닿는 거리
	"stand": 40.0,        # 연격 중 보스가 킬비와 떨어져 서는 거리
	"follow": 260.0,      # 연격 중 보스가 킬비를 따라붙는 속도
	"keep": 90.0,         # 쉬는 동안 거리
	"ring": 0.6,          # 공격 박자 고리가 이 시간 전에 나타나 줄어든다
	"rest": 1.4,          # 연격 사이 쉬는 시간
	"strike_mult": 1.0,   # 할퀴기 피해 = 보스 damage × 이 값
	# 패링 성공 슬로모션: 게임 속도 slow_scale로 slow_time초(실제 시간). 연격 마지막 한 방은 slow_last초로 길게
	"slow_scale": 0.3, "slow_time": 0.22, "slow_last": 0.55,
}

## 구미호 연격 박자: 숫자는 앞 타격과의 간격(초). 첫 숫자는 예고부터 첫 타까지.
const GUMIHO_COMBOS := [
	[0.9, 0.55, 0.55],             # 팅 팅 팅
	[0.9, 0.45, 0.45, 0.9],        # 팅 팅 팅 . 팅 (늦게 오는 마지막 한 방)
	[0.9, 0.8, 0.3],               # 팅 ... 팅팅
]
## 체력 절반 아래: 더 길고 엇박이 섞인다
const GUMIHO_COMBOS_P2 := [
	[0.8, 0.4, 0.4, 0.4, 0.4],     # 다섯 연타
	[0.8, 0.3, 0.3, 0.8, 0.3],     # 팅팅팅 . 팅팅
	[0.8, 0.6, 0.25, 0.25, 0.7],   # 팅 . 팅팅팅 . 팅
]

## 테스트용 치트키(F1~F7). 출시 빌드에서는 false로.
## F1 무적 · F2 레벨업 · F3 다음 보스 · F4 1분 건너뛰기 · F5 특수 스킬 강화 · F6 잡몹 전부 처치 · F7 구미호 결투 바로 시작
const CHEATS := true

## 경험치 보석 획득량 배율
const XP_MULT := 1.1

static func xp_for_level(level: int) -> int:
	var n := level - 1
	return int(5 + n * 10 + n * n * 0.6)
