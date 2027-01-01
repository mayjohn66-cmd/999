extends RefCounted
## 스킬 개조의 한 줄 글을 읽는 법. 기획표(skill_mods.csv)의 line_up_ko · line_down_ko는 힘줄 말을 [대괄호]로 묶어 둔다.
## 만화 컷은 그 말에 형광펜을 칠하고, 휴대폰은 괄호만 떼고 한 줄로 적는다.

## "투척 속도 [×2.2] · [자동 연사]" → [["투척 속도 ", false], ["×2.2", true], [" · ", false], ["자동 연사", true]]
static func parts(line: String) -> Array:
	var out := []
	var from := 0
	while from<line.length():
		var a := line.find("[",from)
		var b := line.find("]",a) if a>=0 else -1
		if b<0:
			out.append([line.substr(from),false])
			break
		if a>from:
			out.append([line.substr(from,a-from),false])
		out.append([line.substr(a+1,b-a-1),true])
		from = b+1
	return out

static func plain(line: String) -> String:
	return line.replace("[","").replace("]","")
