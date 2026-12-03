import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import '../../theme/app_theme.dart';
import '../../constants/legal_texts.dart';
import '../../providers/user_provider.dart';
import '../../models/user_profile.dart';
import '../main_shell.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _pageCtrl = PageController();
  int _page = 0;

  // Step 1 — identity
  String _userType = ''; // 'patient' | 'professional'
  bool _agreedLegal = false; // 已阅读并同意《用户协议》和《隐私政策》

  // Step 2 patient — disease
  final Set<String> _diseases = {};
  String _recoveryStatus = '';
  // Step 2 professional
  final Set<String> _specialties = {};
  final _hospitalCtrl = TextEditingController();
  final _realNameCtrl = TextEditingController();
  String _profTitle = '';

  // Step 3 — personal info
  final _nicknameCtrl = TextEditingController();
  String _occupation = '';
  String _region = '';
  String? _avatarPath;

  // Verification was moved out of onboarding into the 我的 tab; onboarding ends
  // after basic info for both patients and professionals.
  static const _totalPages = 3;

  @override
  void initState() {
    super.initState();
    // Rebuild so _canProceed re-evaluates as the user types into text fields
    // (e.g. professional hospital/real-name, patient nickname). Without this
    // the "下一步" button stays disabled after typing.
    void rebuild() => setState(() {});
    _hospitalCtrl.addListener(rebuild);
    _realNameCtrl.addListener(rebuild);
    _nicknameCtrl.addListener(rebuild);
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    _hospitalCtrl.dispose();
    _realNameCtrl.dispose();
    _nicknameCtrl.dispose();
    super.dispose();
  }

  void _next() {
    // The first screen requires agreeing to the legal documents before moving on.
    if (_page == 0 && !_agreedLegal) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请先同意用户协议和隐私政策'), behavior: SnackBarBehavior.floating),
      );
      return;
    }
    if (_page < _totalPages - 1) {
      _pageCtrl.nextPage(duration: const Duration(milliseconds: 350), curve: Curves.easeInOut);
      setState(() => _page++);
    } else {
      _finish();
    }
  }

  bool get _canProceed {
    switch (_page) {
      case 0:
        return _userType.isNotEmpty;
      case 1:
        if (_userType == 'patient') return _diseases.isNotEmpty && _recoveryStatus.isNotEmpty;
        return _specialties.isNotEmpty && _hospitalCtrl.text.isNotEmpty && _realNameCtrl.text.isNotEmpty && _profTitle.isNotEmpty;
      case 2:
        // Professionals don't fill nickname/occupation on this page — their info came from page 1
        if (_userType == 'professional') return true;
        return _nicknameCtrl.text.isNotEmpty && _occupation.isNotEmpty;
      default:
        return true;
    }
  }

  Future<void> _finish() async {
    try {
      final profile = UserProfile(
        nickname: _userType == 'professional'
            ? '${_hospitalCtrl.text} · ${_realNameCtrl.text}$_profTitle'
            : _nicknameCtrl.text.isNotEmpty ? _nicknameCtrl.text : '帆儿',
        diseases: _userType == 'patient' ? _diseases.toList() : [],
        userType: _userType,
        recoveryStatus: _userType == 'patient' ? _recoveryStatus : null,
        specialties: _userType == 'professional' ? _specialties.toList() : [],
        hospital: _userType == 'professional' ? _hospitalCtrl.text : null,
        realName: _userType == 'professional' ? _realNameCtrl.text : null,
        title: _userType == 'professional' ? _profTitle : null,
        occupation: _occupation.isNotEmpty ? _occupation : null,
        region: _region.isNotEmpty ? _region : null,
        avatarPath: _avatarPath,
        createdAt: DateTime.now(),
      );

      await context.read<UserProvider>().completeOnboarding(profile);

      // Show active-period dialog for patients in active episode
      if (_userType == 'patient' && _recoveryStatus == 'active' && mounted) {
        await _showActivePeriodDialog();
      }

      if (mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const MainShell()),
        );
      }
    } catch (e, s) {
      debugPrint('[ONBOARDING] _finish error: $e\n$s');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('保存失败，请重试：$e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _showActivePeriodDialog() async {
    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('温馨提示', style: TextStyle(color: AppColors.primary)),
        content: const Text(
          '我们建议你的家属也下载扬帆健康，陪伴你度过这段时间。',
          style: TextStyle(height: 1.6),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('好的')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('分享给家属'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            _buildProgressBar(),
            Expanded(
              child: PageView(
                controller: _pageCtrl,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  _Step1Identity(
                    selected: _userType,
                    onSelect: (v) => setState(() => _userType = v),
                    agreedLegal: _agreedLegal,
                    onAgreeChanged: (v) => setState(() => _agreedLegal = v),
                  ),
                  if (_userType == 'professional')
                    _Step2Professional(
                      specialties: _specialties,
                      hospitalCtrl: _hospitalCtrl,
                      realNameCtrl: _realNameCtrl,
                      selectedTitle: _profTitle,
                      onTitleSelect: (v) => setState(() => _profTitle = v),
                      onSpecialtyToggle: (v) => setState(() {
                        _specialties.contains(v) ? _specialties.remove(v) : _specialties.add(v);
                      }),
                    )
                  else
                    _Step2Patient(
                      diseases: _diseases,
                      recoveryStatus: _recoveryStatus,
                      onDiseaseToggle: (v) => setState(() {
                        _diseases.contains(v) ? _diseases.remove(v) : _diseases.add(v);
                      }),
                      onStatusSelect: (v) => setState(() => _recoveryStatus = v),
                    ),
                  _Step3PersonalInfo(
                    nicknameCtrl: _nicknameCtrl,
                    occupation: _occupation,
                    region: _region,
                    avatarPath: _avatarPath,
                    onAvatarSelected: (path) => setState(() => _avatarPath = path),
                    onOccupationSelect: (v) => setState(() => _occupation = v),
                    onRegionChange: (v) => setState(() => _region = v),
                    isProfessional: _userType == 'professional',
                  ),
                ],
              ),
            ),
            _buildBottom(),
          ],
        ),
      ),
    );
  }

  Widget _buildProgressBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
      child: Row(
        children: List.generate(_totalPages, (i) {
          return Expanded(
            child: Container(
              height: 4,
              margin: EdgeInsets.only(right: i < _totalPages - 1 ? 6 : 0),
              decoration: BoxDecoration(
                color: i <= _page ? AppColors.primary : AppColors.divider,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildBottom() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
      child: Column(
        children: [
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _canProceed ? _next : null,
              child: Text(_page == _totalPages - 1 ? '开始使用' : '下一步'),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Step 1: Identity ─────────────────────────────────────────────────────────

class _Step1Identity extends StatelessWidget {
  final String selected;
  final ValueChanged<String> onSelect;
  final bool agreedLegal;
  final ValueChanged<bool> onAgreeChanged;
  const _Step1Identity({
    required this.selected,
    required this.onSelect,
    required this.agreedLegal,
    required this.onAgreeChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 24),
          const Text('你好，欢迎来到扬帆健康', style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
          const SizedBox(height: 8),
          const Text('请告诉我们你的身份', style: TextStyle(fontSize: 15, color: AppColors.textSecondary)),
          const SizedBox(height: 40),
          _IdentityCard(
            icon: Icons.favorite_outline,
            title: '我是精神疾病患者 / 康复者 / 家属',
            subtitle: '记录健康数据，陪伴康复之路',
            selected: selected == 'patient',
            onTap: () => onSelect('patient'),
          ),
          const SizedBox(height: 16),
          _IdentityCard(
            icon: Icons.medical_services_outlined,
            title: '我是精神疾病治疗专业从业者',
            subtitle: '医生、护士、心理治疗师、社工',
            selected: selected == 'professional',
            onTap: () => onSelect('professional'),
          ),
          const Spacer(),
          _buildLegalConsent(context),
        ],
      ),
    );
  }

  Widget _buildLegalConsent(BuildContext context) {
    const linkStyle = TextStyle(fontSize: 13, color: AppColors.primary, fontWeight: FontWeight.w600);
    const plainStyle = TextStyle(fontSize: 13, color: AppColors.textSecondary);
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(
        width: 24,
        height: 24,
        child: Checkbox(
          value: agreedLegal,
          onChanged: (v) => onAgreeChanged(v ?? false),
          activeColor: AppColors.primary,
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Text('已阅读并同意', style: plainStyle),
            GestureDetector(
              onTap: () => _showLegalDialog(context, '用户协议', LegalTexts.userAgreement),
              child: const Text('《用户协议》', style: linkStyle),
            ),
            const Text('和', style: plainStyle),
            GestureDetector(
              onTap: () => _showLegalDialog(context, '隐私政策', LegalTexts.privacyPolicy),
              child: const Text('《隐私政策》', style: linkStyle),
            ),
          ],
        ),
      ),
    ]);
  }
}

/// Shows the full legal text in a scrollable dialog.
void _showLegalDialog(BuildContext context, String title, String body) {
  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text(title),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Text(body, style: const TextStyle(fontSize: 13, height: 1.7, color: AppColors.textPrimary)),
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('关闭'))],
    ),
  );
}

class _IdentityCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  const _IdentityCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary.withAlpha(20) : Colors.white,
          border: Border.all(color: selected ? AppColors.primary : AppColors.divider, width: selected ? 2 : 1),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: selected ? AppColors.primary : AppColors.background,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: selected ? Colors.white : AppColors.textSecondary),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: selected ? AppColors.primary : AppColors.textPrimary)),
                  const SizedBox(height: 4),
                  Text(subtitle, style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                ],
              ),
            ),
            if (selected) const Icon(Icons.check_circle, color: AppColors.primary),
          ],
        ),
      ),
    );
  }
}

// ─── Step 2 Patient: Disease ──────────────────────────────────────────────────

class _Step2Patient extends StatelessWidget {
  final Set<String> diseases;
  final String recoveryStatus;
  final ValueChanged<String> onDiseaseToggle;
  final ValueChanged<String> onStatusSelect;

  const _Step2Patient({
    required this.diseases,
    required this.recoveryStatus,
    required this.onDiseaseToggle,
    required this.onStatusSelect,
  });

  static const _options = ['焦虑症', '强迫症', '抑郁症', '精神病性障碍', '双相情感障碍', '躁狂症', '失眠', 'ADHD', 'PTSD', '其他'];
  static const _statusOptions = [('active', '发作期'), ('recovering', '康复中'), ('stopped', '已完全停药')];

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 16),
          const Text('你正在康复的路上', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
          const SizedBox(height: 8),
          const Text('告诉我们你的情况，我们会为你定制记录功能', style: TextStyle(fontSize: 14, color: AppColors.textSecondary)),
          const SizedBox(height: 28),
          const Text('我确诊的疾病是（可多选）', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: _options.map((d) {
              final sel = diseases.contains(d);
              return FilterChip(
                label: Text(d),
                selected: sel,
                onSelected: (_) => onDiseaseToggle(d),
                backgroundColor: AppColors.chipUnselectedBg,
                selectedColor: AppColors.chipSelectedBg,
                checkmarkColor: Colors.white,
                labelStyle: TextStyle(color: sel ? Colors.white : AppColors.chipUnselectedText, fontWeight: sel ? FontWeight.w600 : FontWeight.normal),
                side: BorderSide(color: sel ? AppColors.chipSelectedBg : AppColors.chipUnselectedBorder),
              );
            }).toList(),
          ),
          const SizedBox(height: 28),
          const Text('我的康复状态', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          ..._statusOptions.map((opt) {
            final (val, label) = opt;
            final selected = recoveryStatus == val;
            return GestureDetector(
              onTap: () => onStatusSelect(val),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Icon(
                      selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                      color: selected ? AppColors.primary : AppColors.textSecondary,
                    ),
                    const SizedBox(width: 12),
                    Text(label, style: TextStyle(color: selected ? AppColors.primary : AppColors.textPrimary, fontWeight: selected ? FontWeight.w600 : FontWeight.normal)),
                  ],
                ),
              ),
            );
          }),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.primary.withAlpha(15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Text(
              '选择后，App 会为你优先显示相关记录功能，你随时可以在「我的」中修改。',
              style: TextStyle(fontSize: 13, color: AppColors.primary, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Step 2 Professional: Info ────────────────────────────────────────────────

class _Step2Professional extends StatelessWidget {
  final Set<String> specialties;
  final TextEditingController hospitalCtrl;
  final TextEditingController realNameCtrl;
  final String selectedTitle;
  final ValueChanged<String> onTitleSelect;
  final ValueChanged<String> onSpecialtyToggle;

  const _Step2Professional({
    required this.specialties,
    required this.hospitalCtrl,
    required this.realNameCtrl,
    required this.selectedTitle,
    required this.onTitleSelect,
    required this.onSpecialtyToggle,
  });

  static const _options = ['焦虑症', '强迫症', '抑郁症', '精神病性障碍', '双相情感障碍', '躁狂症', '失眠', 'ADHD', 'PTSD', '其他'];
  static const _titles = ['医生', '护士', '心理治疗师', '社工', '其他'];

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 16),
          const Text('从业信息', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
          const SizedBox(height: 24),
          TextField(controller: hospitalCtrl, decoration: const InputDecoration(labelText: '所在医院 *', hintText: '请输入医院名称')),
          const SizedBox(height: 16),
          TextField(controller: realNameCtrl, decoration: const InputDecoration(labelText: '姓名 *', hintText: '请输入真实姓名')),
          const SizedBox(height: 20),
          const Text('职称', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _titles.map((t) {
              final sel = selectedTitle == t;
              return ChoiceChip(
                label: Text(t),
                selected: sel,
                onSelected: (_) => onTitleSelect(t),
                backgroundColor: AppColors.chipUnselectedBg,
                selectedColor: AppColors.chipSelectedBg,
                labelStyle: TextStyle(color: sel ? Colors.white : AppColors.chipUnselectedText, fontWeight: sel ? FontWeight.w600 : FontWeight.normal),
                side: BorderSide(color: sel ? AppColors.chipSelectedBg : AppColors.chipUnselectedBorder),
              );
            }).toList(),
          ),
          const SizedBox(height: 20),
          const Text('擅长治疗的疾病（可多选）', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _options.map((d) {
              final sel = specialties.contains(d);
              return FilterChip(
                label: Text(d),
                selected: sel,
                onSelected: (_) => onSpecialtyToggle(d),
                backgroundColor: AppColors.chipUnselectedBg,
                selectedColor: AppColors.chipSelectedBg,
                checkmarkColor: Colors.white,
                labelStyle: TextStyle(color: sel ? Colors.white : AppColors.chipUnselectedText, fontWeight: sel ? FontWeight.w600 : FontWeight.normal),
                side: BorderSide(color: sel ? AppColors.chipSelectedBg : AppColors.chipUnselectedBorder),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

// ─── Step 3: Personal Info ────────────────────────────────────────────────────

class _Step3PersonalInfo extends StatelessWidget {
  final TextEditingController nicknameCtrl;
  final String occupation;
  final String region;
  final String? avatarPath;
  final ValueChanged<String> onAvatarSelected;
  final ValueChanged<String> onOccupationSelect;
  final ValueChanged<String> onRegionChange;
  final bool isProfessional;

  const _Step3PersonalInfo({
    required this.nicknameCtrl,
    required this.occupation,
    required this.region,
    required this.avatarPath,
    required this.onAvatarSelected,
    required this.onOccupationSelect,
    required this.onRegionChange,
    required this.isProfessional,
  });

  Future<void> _pickAvatar() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (picked == null) return;
    // Persist the image into the app documents directory so it survives the
    // temporary cache the picker returns; store the saved path in parent state.
    final dir = await getApplicationDocumentsDirectory();
    final ext = picked.path.contains('.') ? picked.path.split('.').last : 'jpg';
    final fileName = 'avatar_${DateTime.now().millisecondsSinceEpoch}.$ext';
    final saved = await File(picked.path).copy('${dir.path}/$fileName');
    onAvatarSelected(saved.path);
  }

  static const _occupations = ['学生', '上班族', '自由职业', '待业·休息中', '退休', '其他'];

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 16),
          const Text('个人信息', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
          const SizedBox(height: 24),
          // Avatar — tap to pick from gallery
          Center(
            child: GestureDetector(
              onTap: _pickAvatar,
              child: Stack(
                children: [
                  CircleAvatar(
                    radius: 44,
                    backgroundColor: AppColors.primary.withAlpha(30),
                    backgroundImage: avatarPath != null ? FileImage(File(avatarPath!)) : null,
                    child: avatarPath == null
                        ? const Icon(Icons.sailing, size: 44, color: AppColors.primary)
                        : null,
                  ),
                  Positioned(
                    bottom: 0, right: 0,
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
                      child: const Icon(Icons.camera_alt, size: 14, color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          if (!isProfessional) ...[
            TextField(controller: nicknameCtrl, decoration: const InputDecoration(labelText: '昵称 *', hintText: '请输入昵称')),
            const SizedBox(height: 20),
            const Text('职业', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8, runSpacing: 8,
              children: _occupations.map((o) {
                final sel = occupation == o;
                return ChoiceChip(
                  label: Text(o),
                  selected: sel,
                  onSelected: (_) => onOccupationSelect(o),
                  backgroundColor: AppColors.chipUnselectedBg,
                  selectedColor: AppColors.chipSelectedBg,
                  labelStyle: TextStyle(color: sel ? Colors.white : AppColors.chipUnselectedText, fontWeight: sel ? FontWeight.w600 : FontWeight.normal),
                  side: BorderSide(color: sel ? AppColors.chipSelectedBg : AppColors.chipUnselectedBorder),
                );
              }).toList(),
            ),
          ],
          const SizedBox(height: 20),
          TextField(
            decoration: const InputDecoration(labelText: '所在地区（可选）', hintText: '如：北京市'),
            onChanged: onRegionChange,
          ),
        ],
      ),
    );
  }
}

