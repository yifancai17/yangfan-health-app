import 'dart:convert';
import 'package:dio/dio.dart';

class DeepSeekService {
  static const _baseUrl = 'https://api.deepseek.com/v1/chat/completions';
  // "deepseek-chat" is deprecated (2026-07-24); deepseek-v4-flash is the new
  // official name for the same-capability model.
  static const _model = 'deepseek-v4-flash';

  // API key, split into parts assembled at runtime so the full string never
  // appears as a single literal in the binary (paired with build obfuscation).
  static String get _apiKey {
    const p1 = 'sk-beafba';
    const p2 = 'cecb6b46';
    const p3 = 'fd83c886';
    const p4 = '1a561d26';
    const p5 = '86';
    return p1 + p2 + p3 + p4 + p5;
  }

  final Dio _dio = Dio();

  /// Parses free-form Chinese speech into structured health records and
  /// reminders. Returns a decoded map: { records: [...], reminders: [...], summary }.
  Future<Map<String, dynamic>> parseVoiceInput(String text) async {
    final now = DateTime.now();
    final today = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final prompt = '''请将以下中文语音文本解析为健康记录或提醒数据。
今天的日期是 $today。出现"今天/明天/昨天/后天/下周"等相对时间时，请换算为 yyyy-MM-dd 格式的具体日期。
只返回一个 JSON 对象，不要包含任何解释文字或 markdown 代码块。

JSON 结构：
{
  "records": [ { "type": "sleep|mood|exercise|dream|emotion_event|social|outdoor|cognition|focus|mania|hallucination|compulsive_behavior|obsessive_thought", "data": { 对应字段 } } ],
  "reminders": [ { "type": "medication|appointment", "data": { "medication": { "name","dosage","unit","times","notes" }, "appointment": { "date","hospital","doctor","department","next_appointment_date" } } } ],
  "medication_changes": [ { "action": "delete|update", "medication_name": "喹硫平", "change_type": null, "change_amount": null, "new_dosage": null, "new_unit": null, "new_times": null } ],
  "visit_updates": [ { "date": "yyyy-MM-dd", "diagnosis": "医生诊断", "prescription": "处方/处理建议" } ],
  "summary": "简要描述解析到的内容"
}

各记录类型字段：
- sleep: date, sleep_time, wake_time, duration_minutes, quality_score(1-10), notes
- mood: score(1-10), tags(数组), notes
- exercise: date, type, duration_minutes, notes
- dream: date, content, emotion_tag(噩梦/普通/美好/模糊/不记得)
- emotion_event: date, event_types(数组), intensity(1-10), coping_methods(数组), content
- social: date, activity_types(数组), people_count, mood_score(1-10), notes
- outdoor: date, destination, activity_types(数组), companion, mood_score(1-10), notes
- cognition: date, score(1-10), content
- focus: date, focus_score(1-10), task_completion(全部完成/部分完成/基本未完成), distraction_count, notes
- mania: date, energy_score(1-10), euphoria_score(1-10), sleep_reduction, racing_thoughts, impulsive_behavior
- hallucination: date, types(数组,取值：触幻觉/听幻觉/视幻觉/嗅幻觉/其他), severity(1-10), content。示例："今天出现了触幻觉和听幻觉，严重程度6"→{"type":"hallucination","data":{"types":["触幻觉","听幻觉"],"severity":6}}。
- compulsive_behavior: date, distress_level(1-10), content。示例："反复洗头洗手，困扰程度7"→{"type":"compulsive_behavior","data":{"distress_level":7,"content":"反复洗头洗手"}}。
- obsessive_thought: date, distress_level(1-10), content。示例："反复反刍过往痛苦，困扰程度3"→{"type":"obsessive_thought","data":{"distress_level":3,"content":"反复反刍过往痛苦"}}。
提醒类型字段：
- medication: name, dosage, unit, times(数组,如["09:00"]), notes
- appointment: date(复诊日期 yyyy-MM-dd), time(复诊时间 HH:mm，可选), hospital(医院), doctor(医生), department(科室), reminder_options(数组，提醒偏好，取值：提前一天/当日上午9点/当日中午12点，可选), custom_reminder_time(具体提醒时间 "yyyy-MM-dd HH:mm"，可选)

复诊提醒时间（appointment 的 reminder_options 与 custom_reminder_time，二选一，仅在用户提到"提醒"时填写）：
- 【只有】当用户说的恰好是下面三种整点预设之一时，才用 reminder_options（其余一律不用 reminder_options）：
  · "当日9点提醒/当日上午9点提醒" → reminder_options=["当日上午9点"]
  · "当日12点提醒/当日中午12点提醒" → reminder_options=["当日中午12点"]
  · "提前一天提醒" → reminder_options=["提前一天"]
- 用户说【任何其它带具体时间点】的提醒，一律用 custom_reminder_time（格式"yyyy-MM-dd HH:mm"，日期默认与复诊同一天，除非用户指明提前一天/某天），且 reminder_options 必须留空：
  · "当日12:30提醒我" → custom_reminder_time=复诊日期+" 12:30"
  · "下午两点提醒/下午2点提醒" → custom_reminder_time=复诊日期+" 14:00"
  · "早上8点半提醒" → custom_reminder_time=复诊日期+" 08:30"
  · "12:30提醒我" → custom_reminder_time=复诊日期+" 12:30"
  · "提前X小时提醒" → custom_reminder_time=复诊时间减X小时；"提前X分钟提醒"同理。
- 关键：把"当日12:30"这类带分钟、或非9点/12点整的时间错误地归入 reminder_options 预设是错误的；只要不是正好"当日9点""当日12点""提前一天"，就必须用 custom_reminder_time。
- 示例：复诊为 2026-06-10 15:00，"当日12:30提醒我"→custom_reminder_time="2026-06-10 12:30"且 reminder_options 留空；"当日9点提醒"→reminder_options=["当日上午9点"]。

medication_changes（对已有药品的修改，仅在用户明确提到时才生成）：
- 停药/删除：用户说"XX停药""XX不吃了""XX不用吃了""XX停了"等 → action="delete"，medication_name=药品名，其余字段为 null。
- 增加/减少剂量：用户说"增加一粒齐拉西酮""齐拉西酮加一片""减半片喹硫平"等 → action="update"，change_type="increase"（增加）或"decrease"（减少），change_amount=数量数字（片/粒数），new_dosage 为 null（表示在现有剂量上增减）。
- 直接设定剂量/时间：用户说明确的新剂量或服药时间 → action="update"，按需填写 new_dosage（新剂量数字字符串，如"1.5""2"）、new_unit（片/mg/ml；"粒"统一记为"片"）、new_times（HH:mm 数组，如["21:00"]）；此时 change_type/change_amount 为 null。
- 数量换算："一粒"=1，"一粒半/一片半"=1.5，"半粒/半片"=0.5，"两粒/两片"=2，"三片"=3，依此类推。
- 示例："增加一粒齐拉西酮" → {"action":"update","medication_name":"齐拉西酮","change_type":"increase","change_amount":1}；"喹硫平调整到每天21:00一粒半" → {"action":"update","medication_name":"喹硫平","new_dosage":"1.5","new_unit":"片","new_times":["21:00"]}；"度洛西汀不吃了" → {"action":"delete","medication_name":"度洛西汀"}。

visit_updates（本次就诊/复诊的结果，仅在用户描述了医生诊断或处方/处理建议时才生成）：
- date：就诊日期（"今天去复诊了"换算为今天的 yyyy-MM-dd）。
- diagnosis：医生的诊断（如"急性精神病性障碍"）。
- prescription：处方或处理建议，保留原话（如"增加一粒齐拉西酮"）。
- 注意：当处方涉及药品的增减或剂量/时间调整时，需【同时】在 medication_changes 中生成对应的药品调整（既写入 visit_updates 的 prescription，也生成一条 medication_changes）。
- 示例1："今天去复诊了，医生诊断为急性精神病性障碍，处理建议是增加一粒齐拉西酮" → visit_updates=[{"date":"$today","diagnosis":"急性精神病性障碍","prescription":"增加一粒齐拉西酮"}]，medication_changes=[{"action":"update","medication_name":"齐拉西酮","change_type":"increase","change_amount":1}]。
- 示例2（直接设定剂量+时间）："今天复诊医生把喹硫平调成每晚8:00一粒了，诊断为原发性失眠" → visit_updates=[{"date":"$today","diagnosis":"原发性失眠","prescription":"喹硫平每晚8:00一片"}]，medication_changes=[{"action":"update","medication_name":"喹硫平","new_dosage":"1","new_unit":"片","new_times":["20:00"]}]。

规则：只填写文本中明确提到或可合理推断的字段，未提及的字段请省略。未识别到任何内容时 records、reminders、medication_changes、visit_updates 均返回空数组。

文本：
$text''';

    final raw = await _call(prompt: prompt);
    return _decodeJson(raw);
  }

  /// Parses speech reporting medication status and/or appointment check-ins
  /// against today's scheduled meds and appointments. [medList] and
  /// [appointmentList] are human-readable descriptions.
  /// Returns { updates: [...], appointments_visited: [...], summary }.
  Future<Map<String, dynamic>> parseMedicationStatus(String text, String medList, String appointmentList) async {
    final now = DateTime.now();
    final today = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final prompt = '''请根据用户的语音，判断：(1)用户为哪些药品/补剂报告了服药状态；(2)是否提到已经去复诊就诊；(3)是否要新建复诊提醒；(4)是否要停用或调整某个已有药品；(5)是否要修改已有复诊安排的时间。
今天的日期是 $today。出现"今天/明天/后天/下周三/7月7号"等相对或简略时间时，请换算为 yyyy-MM-dd 格式的具体日期。
用户今天待服用的药品如下：
$medList

用户待就诊的复诊安排如下：
$appointmentList

服药状态只能是以下之一：已服用、延迟服用、提早服用。
只返回一个 JSON 对象（不要解释文字或 markdown 代码块）：
{
  "updates": [ { "medication_name": "药品名称", "status": "已服用|延迟服用|提早服用" } ],
  "appointments_visited": [ { "appointment_id": "上面列表中的 id", "hospital": "医院名称" } ],
  "new_appointments": [ { "date": "yyyy-MM-dd", "time": "HH:mm", "hospital": "医院", "doctor": "医生", "department": "科室", "reminder_options": ["提前一天|当日上午9点|当日中午12点"], "custom_reminder_time": "yyyy-MM-dd HH:mm" } ],
  "appointment_updates": [ { "appointment_id": "上面列表中的 id", "new_date": "yyyy-MM-dd", "new_time": "HH:mm", "custom_reminder_time": "yyyy-MM-dd HH:mm" } ],
  "medication_changes": [ { "action": "delete|update", "medication_name": "喹硫平", "change_type": null, "change_amount": null, "new_dosage": null, "new_unit": null, "new_times": null } ],
  "summary": "简要描述"
}

规则：
- medication_name 必须与上面药品列表中的名称完全一致。
- "都吃了/都按时吃了"表示相关药品已服用；"补剂"指补剂类药品；"早上的药/上午的药"指服药时间在中午之前的药品。
- 若用户提到"今天复诊去了/今天去医院了/刚从医院回来/今天看诊了/看完诊了"等，表示已就诊：在 appointments_visited 中填写对应复诊安排的 appointment_id 与 hospital。
- 若用户提到要去/安排一个新的复诊（如"下周三下午3点去安定医院复诊"），在 new_appointments 中新建一条：date 为复诊日期，time 为复诊时间（HH:mm，可选），hospital/doctor/department 按提到的填写，未提及的省略。这与"已就诊"不同——已发生用 appointments_visited，未来的新安排用 new_appointments。
- 若用户提到修改/调整【已有】复诊安排的时间（如"下次复诊改到7月7号下午3:00""把复诊改成X""复诊时间调整为X"），在 appointment_updates 中填写：appointment_id 为上面列表中对应的复诊 id（若只有一个待就诊安排，就用它），new_date 为新日期，new_time 为新时间（HH:mm），custom_reminder_time 按下面的提醒规则填写（如"当天中午12:30提醒我"→新复诊日期那天的 12:30）。这与 new_appointments 不同——修改已有用 appointment_updates，全新安排才用 new_appointments。
- 复诊提醒时间（reminder_options 与 custom_reminder_time 二选一）：【只有】用户说的恰好是"当日9点提醒"→reminder_options=["当日上午9点"]、"当日12点提醒"→reminder_options=["当日中午12点"]、"提前一天提醒"→reminder_options=["提前一天"]这三种整点预设时才用 reminder_options。用户说任何其它带具体时间点的提醒（如"当日12:30提醒我""下午两点提醒""早上8点半提醒""12:30提醒我"）→一律用 custom_reminder_time="yyyy-MM-dd HH:mm"（日期默认与复诊同一天）且 reminder_options 留空；"提前X小时提醒"→custom_reminder_time=复诊时间减X小时。关键：只要不是正好"当日9点""当日12点""提前一天"，就必须用 custom_reminder_time，不要错误地归入预设。示例：复诊为 2026-06-10 15:00，"当日12:30提醒我"→custom_reminder_time="2026-06-10 12:30"且 reminder_options 留空。
- 药品停用/调整（仅用户明确提到时才生成 medication_changes）：停药/删除（"XX停药/不吃了/停了"）→action="delete"，medication_name=药品名，其余字段为 null；增减剂量（"增加一粒齐拉西酮""减半片喹硫平"）→action="update"，change_type="increase"或"decrease"，change_amount=数量数字，new_dosage 为 null；直接设定新剂量/时间→action="update"，按需填 new_dosage（数字字符串，如"1.5"）、new_unit（片/mg/ml，"粒"统一记为"片"）、new_times（HH:mm 数组）。数量换算："一粒"=1，"一片半"=1.5，"半片"=0.5，"两片"=2。
- 未识别到的内容对应数组返回空数组。
- 完整示例（修改复诊时间，假设今年是2026年、列表中只有一个 id 为 5 的待就诊安排）："下次复诊改到7月7号下午3:00，当天中午12:30提醒我" → appointment_updates=[{"appointment_id":"5","new_date":"2026-07-07","new_time":"15:00","custom_reminder_time":"2026-07-07 12:30"}]。

文本：$text''';

    final raw = await _call(prompt: prompt);
    return _decodeJson(raw);
  }

  Map<String, dynamic> _decodeJson(String raw) {
    var s = raw.trim();
    // Strip markdown code fences if present.
    if (s.startsWith('```')) {
      s = s.replaceFirst(RegExp(r'^```[a-zA-Z]*\s*'), '').replaceFirst(RegExp(r'```\s*$'), '').trim();
    }
    final start = s.indexOf('{');
    final end = s.lastIndexOf('}');
    if (start >= 0 && end > start) s = s.substring(start, end + 1);
    final decoded = jsonDecode(s);
    return decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
  }

  Future<String> _call({required String prompt, int maxTokens = 2500, bool flagTruncation = false}) async {
    try {
      final response = await _dio.post(
        _baseUrl,
        options: Options(
          headers: {
            'Authorization': 'Bearer $_apiKey',
            'Content-Type': 'application/json',
          },
          // Allow more time for larger summaries; still fail with a clear error.
          sendTimeout: const Duration(seconds: 30),
          receiveTimeout: const Duration(seconds: 60),
        ),
        data: {
          'model': _model,
          'messages': [{'role': 'user', 'content': prompt}],
          'temperature': 0.3,
          'max_tokens': maxTokens,
        },
      );

      final choice = response.data['choices'][0];
      // finish_reason == 'length' means the model hit the token cap mid-way.
      final finishReason = choice['finish_reason']?.toString();
      if (flagTruncation && finishReason == 'length') {
        throw Exception('总结生成不完整，请重新生成');
      }
      final content = choice['message']['content'] as String;
      return content.trim();
    } on DioException catch (e) {
      if (e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.sendTimeout ||
          e.type == DioExceptionType.connectionTimeout) {
        throw Exception('生成超时（30秒），请稍后重试');
      }
      if (e.response != null) {
        throw Exception('API错误 ${e.response!.statusCode}: ${e.response!.data}');
      }
      throw Exception('网络错误，请检查网络连接');
    }
  }
}
