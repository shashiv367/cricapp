import 'package:flutter/material.dart';
import '../utils/app_colors.dart';
import '../services/match_service.dart';

class CreateMatchScreen extends StatefulWidget {
  const CreateMatchScreen({super.key});

  @override
  State<CreateMatchScreen> createState() => _CreateMatchScreenState();
}

class _TeamScore {
  int runs = 0;
  int wickets = 0;
  int balls = 0;

  double get oversAsDecimal {
    final completedOvers = balls ~/ 6;
    final remainingBalls = balls % 6;
    return double.parse('$completedOvers.$remainingBalls');
  }

  String get formattedOvers => '${balls ~/ 6}.${balls % 6}';
}

class _CreateMatchScreenState extends State<CreateMatchScreen> {
  final _formKey = GlobalKey<FormState>();
  final _teamAController = TextEditingController();
  final _teamBController = TextEditingController();
  final _matchService = MatchService();

  final _teamA = _TeamScore();
  final _teamB = _TeamScore();

  String? _matchId;
  String? _teamAName;
  String? _teamBName;
  bool _saving = false;
  bool _syncingScore = false;

  @override
  void dispose() {
    _teamAController.dispose();
    _teamBController.dispose();
    super.dispose();
  }

  _TeamScore _teamFor(bool isA) => isA ? _teamA : _teamB;

  void _addRuns(bool isA, int runs) {
    setState(() {
      final team = _teamFor(isA);
      team.runs += runs;
      team.balls += 1;
    });
    _pushScore();
  }

  void _addWicket(bool isA) {
    setState(() {
      final team = _teamFor(isA);
      team.wickets = (team.wickets + 1).clamp(0, 10);
      team.balls += 1;
    });
    _pushScore();
  }

  void _addBall(bool isA) {
    setState(() {
      _teamFor(isA).balls += 1;
    });
    _pushScore();
  }

  Future<void> _pushScore() async {
    final id = _matchId;
    if (id == null || _syncingScore) return;
    _syncingScore = true;
    try {
      await _matchService.updateScore(
        matchId: id,
        teamAScore: _teamA.runs,
        teamAWkts: _teamA.wickets,
        teamAOvers: _teamA.oversAsDecimal,
        teamBScore: _teamB.runs,
        teamBWkts: _teamB.wickets,
        teamBOvers: _teamB.oversAsDecimal,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Score sync failed: $e')),
        );
      }
    } finally {
      _syncingScore = false;
    }
  }

  Future<void> _saveMatch() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final nameA = _teamAController.text.trim();
    final nameB = _teamBController.text.trim();

    setState(() => _saving = true);
    try {
      final id = await _matchService.createMatch(
        teamAName: nameA,
        teamBName: nameB,
        venue: null,
        overs: 20,
      );
      if (!mounted) return;
      setState(() {
        _matchId = id;
        _teamAName = nameA;
        _teamBName = nameB;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Match saved to Supabase.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to save match: $e')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Create Match'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Register match',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            Form(
              key: _formKey,
              child: Column(
                children: [
                  _teamInput(
                    controller: _teamAController,
                    label: 'Team A name',
                    icon: Icons.flag,
                  ),
                  _teamInput(
                    controller: _teamBController,
                    label: 'Team B name',
                    icon: Icons.outlined_flag,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _scoreCard(
              title: _teamAName ?? 'Team A',
              team: _teamA,
              onAddRun: (r) => _addRuns(true, r),
              onAddWicket: () => _addWicket(true),
              onAddBall: () => _addBall(true),
            ),
            const SizedBox(height: 12),
            _scoreCard(
              title: _teamBName ?? 'Team B',
              team: _teamB,
              onAddRun: (r) => _addRuns(false, r),
              onAddWicket: () => _addWicket(false),
              onAddBall: () => _addBall(false),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryBlue,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: _saving ? null : _saveMatch,
                child: _saving
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Save match'),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.backgroundCardAlt,
                  foregroundColor: AppColors.textPrimary,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: _matchId == null ? null : _openPlayerStatsSheet,
                child: const Text('Add player stats'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openPlayerStatsSheet() {
    final id = _matchId;
    if (id == null) return;

    final playerNameCtrl = TextEditingController();
    final runsCtrl = TextEditingController();
    final ballsCtrl = TextEditingController();
    final foursCtrl = TextEditingController();
    final sixesCtrl = TextEditingController();
    final wicketsCtrl = TextEditingController();
    final oversCtrl = TextEditingController();
    var selectedTeam = 'A';
    var submitting = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.backgroundCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            Future<void> submit() async {
              final name = playerNameCtrl.text.trim();
              if (name.isEmpty) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(content: Text('Player name is required')),
                );
                return;
              }
              setModalState(() => submitting = true);
              try {
                await _matchService.addPlayerStat(
                  matchId: id,
                  teamId: selectedTeam == 'A'
                      ? (_teamAName ?? '')
                      : (_teamBName ?? ''),
                  playerName: name,
                  runs: int.tryParse(runsCtrl.text.trim()) ?? 0,
                  balls: int.tryParse(ballsCtrl.text.trim()) ?? 0,
                  fours: int.tryParse(foursCtrl.text.trim()) ?? 0,
                  sixes: int.tryParse(sixesCtrl.text.trim()) ?? 0,
                  wickets: int.tryParse(wicketsCtrl.text.trim()) ?? 0,
                  overs: double.tryParse(oversCtrl.text.trim()) ?? 0.0,
                );
                if (!ctx.mounted) return;
                Navigator.pop(ctx);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Player stats saved')),
                  );
                }
              } catch (e) {
                if (ctx.mounted) {
                  setModalState(() => submitting = false);
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    SnackBar(content: Text('Failed: $e')),
                  );
                }
              }
            }

            return Padding(
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
                top: 16,
              ),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Add player stats',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        ChoiceChip(
                          label: Text(_teamAName ?? 'Team A'),
                          selected: selectedTeam == 'A',
                          onSelected: (_) =>
                              setModalState(() => selectedTeam = 'A'),
                        ),
                        const SizedBox(width: 8),
                        ChoiceChip(
                          label: Text(_teamBName ?? 'Team B'),
                          selected: selectedTeam == 'B',
                          onSelected: (_) =>
                              setModalState(() => selectedTeam = 'B'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _styledField(controller: playerNameCtrl, label: 'Player name'),
                    _styledField(
                      controller: runsCtrl,
                      label: 'Runs',
                      keyboardType: TextInputType.number,
                    ),
                    _styledField(
                      controller: ballsCtrl,
                      label: 'Balls',
                      keyboardType: TextInputType.number,
                    ),
                    _styledField(
                      controller: foursCtrl,
                      label: 'Fours',
                      keyboardType: TextInputType.number,
                    ),
                    _styledField(
                      controller: sixesCtrl,
                      label: 'Sixes',
                      keyboardType: TextInputType.number,
                    ),
                    _styledField(
                      controller: wicketsCtrl,
                      label: 'Wickets',
                      keyboardType: TextInputType.number,
                    ),
                    _styledField(
                      controller: oversCtrl,
                      label: 'Overs',
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primaryBlue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: submitting ? null : submit,
                        child: const Text('Save player stats'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    ).whenComplete(() {
      playerNameCtrl.dispose();
      runsCtrl.dispose();
      ballsCtrl.dispose();
      foursCtrl.dispose();
      sixesCtrl.dispose();
      wicketsCtrl.dispose();
      oversCtrl.dispose();
    });
  }

  InputDecoration _inputDecoration(String label, {IconData? prefixIcon}) {
    return InputDecoration(
      prefixIcon: prefixIcon != null
          ? Icon(prefixIcon, color: AppColors.textSecondary)
          : null,
      labelText: label,
      labelStyle: const TextStyle(color: AppColors.textSecondary),
      filled: true,
      fillColor: AppColors.backgroundCardAlt,
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.backgroundCardAlt),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.primaryBlue),
      ),
    );
  }

  Widget _styledField({
    required TextEditingController controller,
    required String label,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        style: const TextStyle(color: AppColors.textPrimary),
        decoration: _inputDecoration(label),
      ),
    );
  }

  Widget _teamInput({
    required TextEditingController controller,
    required String label,
    required IconData icon,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        validator: (v) =>
            (v == null || v.trim().isEmpty) ? 'Required' : null,
        style: const TextStyle(color: AppColors.textPrimary),
        decoration: _inputDecoration(label, prefixIcon: icon),
      ),
    );
  }

  Widget _scoreCard({
    required String title,
    required _TeamScore team,
    required ValueChanged<int> onAddRun,
    required VoidCallback onAddWicket,
    required VoidCallback onAddBall,
  }) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.backgroundCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.backgroundCardAlt),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w700,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${team.runs}/${team.wickets}',
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.bold,
                  fontSize: 20,
                ),
              ),
              Text(
                '${team.formattedOvers} ov',
                style: const TextStyle(color: AppColors.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _pillButton('+1', () => onAddRun(1)),
              _pillButton('+2', () => onAddRun(2)),
              _pillButton('+3', () => onAddRun(3)),
              _pillButton('Four', () => onAddRun(4)),
              _pillButton('Six', () => onAddRun(6)),
              _pillButton('Wicket', onAddWicket, color: AppColors.accentRed),
              _pillButton('+1 ball', onAddBall, color: AppColors.primaryBlue),
            ],
          ),
        ],
      ),
    );
  }

  Widget _pillButton(
    String label,
    VoidCallback onTap, {
    Color color = AppColors.backgroundCardAlt,
  }) {
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Text(
            label,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}
