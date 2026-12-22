// Study mode: flashcard decks generated from annotations, spaced-repetition
// review sessions (SM-2 variant), local statistics and optional JSON export.

import 'dart:async';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/models/study_card.dart';
import 'package:jellybris/services/study_repository.dart';
import 'package:jellybris/services/study_scheduler.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _studyText(BuildContext context, String es, String en) =>
    Localizations.localeOf(context).languageCode.toLowerCase() == 'es'
        ? es
        : en;

String _formatStudyDate(BuildContext context, DateTime date) {
  final local = date.toLocal();
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(local.year, local.month, local.day);
  final diff = day.difference(today).inDays;
  if (diff == 0) return _studyText(context, 'Hoy', 'Today');
  if (diff == 1) return _studyText(context, 'Mañana', 'Tomorrow');
  final mm = local.month.toString().padLeft(2, '0');
  final dd = local.day.toString().padLeft(2, '0');
  return '${local.year}-$mm-$dd';
}

class StudyScreen extends StatefulWidget {
  /// Optional overrides used by widget tests.
  final StudyRepository? repository;
  final String? userId;

  const StudyScreen({super.key, this.repository, this.userId});

  @override
  State<StudyScreen> createState() => _StudyScreenState();
}

class _StudyScreenState extends State<StudyScreen> {
  StudyRepository? _repository;
  String _userId = '';
  List<StudyCard> _cards = [];
  List<StudyDeckSummary> _decks = [];
  StudyStats _stats = const StudyStats();
  String? _selectedDeck;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      var repo = widget.repository;
      var userId = widget.userId;
      if (repo == null || userId == null) {
        final isar = Isar.getInstance();
        if (isar == null) throw StateError('Database not available');
        final prefs = await SharedPreferences.getInstance();
        userId ??= prefs.getString('UserId') ?? '';
        repo ??= StudyRepository(isar);
      }
      _repository = repo;
      _userId = userId;
      await _reload();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  Future<void> _reload() async {
    final repo = _repository;
    if (repo == null) return;
    if (mounted) setState(() => _loading = true);
    try {
      final cards = await repo.listCards(_userId, deckName: _selectedDeck);
      final decks = await repo.deckSummaries(_userId);
      final stats = await repo.stats(_userId, deckName: _selectedDeck);
      if (!mounted) return;
      setState(() {
        _cards = cards;
        _decks = decks;
        _stats = stats;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  Future<void> _generateFromAnnotations() async {
    final repo = _repository;
    if (repo == null) return;
    try {
      final isar = Isar.getInstance();
      final titles = <String, String>{};
      if (isar != null) {
        final entries = await isar.entrys.where().findAll();
        for (final entry in entries) {
          titles[entry.id] = entry.title;
        }
      }
      final created = await repo.generateCardsFromAnnotations(
        _userId,
        bookTitlesById: titles,
      );
      await _reload();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(created == 0
            ? _studyText(context, 'No hay anotaciones nuevas para convertir.',
                'No new annotations to convert.')
            : _studyText(context, 'Se crearon $created tarjetas.',
                '$created cards created.')),
      ));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e')),
        );
      }
    }
  }

  Future<void> _showCardEditor({StudyCard? card}) async {
    final repo = _repository;
    if (repo == null) return;
    final questionController =
        TextEditingController(text: card?.question ?? '');
    final answerController = TextEditingController(text: card?.answer ?? '');
    final deckController = TextEditingController(
      text: card?.deckName ??
          _selectedDeck ??
          _studyText(context, 'General', 'General'),
    );
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(card == null
            ? _studyText(context, 'Nueva tarjeta', 'New card')
            : _studyText(context, 'Editar tarjeta', 'Edit card')),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                key: const Key('studyCardDeckField'),
                controller: deckController,
                decoration: InputDecoration(
                  labelText: _studyText(context, 'Mazo', 'Deck'),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('studyCardQuestionField'),
                controller: questionController,
                maxLines: 3,
                minLines: 2,
                decoration: InputDecoration(
                  labelText: _studyText(context, 'Pregunta', 'Question'),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('studyCardAnswerField'),
                controller: answerController,
                maxLines: 4,
                minLines: 2,
                decoration: InputDecoration(
                  labelText: _studyText(context, 'Respuesta', 'Answer'),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(_studyText(context, 'Cancelar', 'Cancel')),
          ),
          FilledButton(
            key: const Key('studyCardSaveButton'),
            onPressed: () {
              if (questionController.text.trim().isEmpty ||
                  answerController.text.trim().isEmpty) {
                return;
              }
              Navigator.of(dialogContext).pop(true);
            },
            child: Text(_studyText(context, 'Guardar', 'Save')),
          ),
        ],
      ),
    );
    final question = questionController.text.trim();
    final answer = answerController.text.trim();
    final deck = deckController.text.trim();
    questionController.dispose();
    answerController.dispose();
    deckController.dispose();
    if (saved != true || question.isEmpty || answer.isEmpty) return;
    if (card == null) {
      await repo.createCard(
        userId: _userId,
        deckName: deck,
        question: question,
        answer: answer,
      );
    } else {
      card
        ..question = question
        ..answer = answer
        ..deckName = deck.isEmpty ? 'General' : deck;
      await repo.updateCard(card);
    }
    await _reload();
  }

  Future<void> _deleteCard(StudyCard card) async {
    final repo = _repository;
    if (repo == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(_studyText(context, 'Eliminar tarjeta', 'Delete card')),
        content: Text(_studyText(
            context,
            '¿Eliminar esta tarjeta y su historial de repasos?',
            'Delete this card and its review history?')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(_studyText(context, 'Cancelar', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(_studyText(context, 'Eliminar', 'Delete')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await repo.deleteCard(card.id);
    await _reload();
  }

  Future<void> _startReview() async {
    final repo = _repository;
    if (repo == null) return;
    final due = await repo.dueCards(_userId, deckName: _selectedDeck);
    if (!mounted) return;
    if (due.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(_studyText(
            context, 'No hay tarjetas pendientes.', 'No cards due right now.')),
      ));
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => StudyReviewScreen(
          repository: repo,
          userId: _userId,
          initialCards: due,
        ),
      ),
    );
    if (mounted) await _reload();
  }

  Future<void> _exportDeck() async {
    final repo = _repository;
    if (repo == null) return;
    try {
      final json = await repo.exportCardsJson(_userId, deckName: _selectedDeck);
      final location = await getSaveLocation(
        suggestedName: 'jellybris-study-decks.json',
        acceptedTypeGroups: const [
          XTypeGroup(label: 'JSON', extensions: ['json']),
        ],
      );
      if (location == null) return;
      await File(location.path).writeAsString(json, flush: true);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content:
              Text(_studyText(context, 'Mazos exportados.', 'Decks exported.')),
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Future<void> _importDeck() async {
    final repo = _repository;
    if (repo == null) return;
    try {
      final file = await openFile(
        acceptedTypeGroups: const [
          XTypeGroup(label: 'JSON', extensions: ['json']),
        ],
      );
      if (file == null) return;
      final content = await file.readAsString();
      final imported = await repo.importCardsJson(_userId, content);
      await _reload();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(_studyText(context, 'Se importaron $imported tarjetas.',
              '$imported cards imported.')),
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(_studyText(context, 'Modo estudio', 'Study mode')),
        actions: [
          PopupMenuButton<String>(
            key: const Key('studyMenuButton'),
            onSelected: (value) {
              if (value == 'export') unawaited(_exportDeck());
              if (value == 'import') unawaited(_importDeck());
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'export',
                child: Text(_studyText(
                    context, 'Exportar mazos (JSON)', 'Export decks (JSON)')),
              ),
              PopupMenuItem(
                value: 'import',
                child: Text(_studyText(
                    context, 'Importar mazos (JSON)', 'Import decks (JSON)')),
              ),
            ],
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!))
              : RefreshIndicator(
                  onRefresh: _reload,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final compact = constraints.maxWidth < 620;
                      final padding = compact ? 12.0 : 24.0;
                      return ListView(
                        padding: EdgeInsets.all(padding),
                        children: [
                          Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 980),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _buildStats(theme, constraints.maxWidth),
                                  const SizedBox(height: 16),
                                  Wrap(
                                    spacing: 10,
                                    runSpacing: 10,
                                    children: [
                                      FilledButton.icon(
                                        key: const Key('studyReviewButton'),
                                        onPressed: _startReview,
                                        icon: const Icon(Icons.school_rounded),
                                        label: Text(_studyText(
                                          context,
                                          'Repasar ahora (${_stats.dueCards})',
                                          'Review now (${_stats.dueCards})',
                                        )),
                                      ),
                                      OutlinedButton.icon(
                                        key: const Key('studyGenerateButton'),
                                        onPressed: _generateFromAnnotations,
                                        icon: const Icon(Icons.auto_awesome),
                                        label: Text(_studyText(
                                          context,
                                          'Crear desde anotaciones',
                                          'Create from annotations',
                                        )),
                                      ),
                                      OutlinedButton.icon(
                                        key: const Key('studyNewCardButton'),
                                        onPressed: () => _showCardEditor(),
                                        icon: const Icon(Icons.add_rounded),
                                        label: Text(_studyText(
                                          context,
                                          'Nueva tarjeta',
                                          'New card',
                                        )),
                                      ),
                                    ],
                                  ),
                                  if (_decks.length > 1) ...[
                                    const SizedBox(height: 14),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: [
                                        ChoiceChip(
                                          label: Text(_studyText(
                                              context, 'Todos', 'All')),
                                          selected: _selectedDeck == null,
                                          onSelected: (_) {
                                            setState(
                                                () => _selectedDeck = null);
                                            unawaited(_reload());
                                          },
                                        ),
                                        for (final deck in _decks)
                                          ChoiceChip(
                                            label: Text(
                                                '${deck.deckName} (${deck.dueCards}/${deck.totalCards})'),
                                            selected:
                                                _selectedDeck == deck.deckName,
                                            onSelected: (_) {
                                              setState(() => _selectedDeck =
                                                  deck.deckName);
                                              unawaited(_reload());
                                            },
                                          ),
                                      ],
                                    ),
                                  ],
                                  const SizedBox(height: 18),
                                  if (_cards.isEmpty)
                                    _buildEmpty(theme)
                                  else
                                    for (final card in _cards) ...[
                                      _buildCardTile(theme, card),
                                      const SizedBox(height: 10),
                                    ],
                                ],
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
    );
  }

  Widget _buildStats(ThemeData theme, double maxWidth) {
    final columns = maxWidth >= 760 ? 4 : 2;
    final spacing = 10.0;
    final tileWidth = (maxWidth - spacing * (columns - 1)) / columns;
    final items = [
      (
        _studyText(context, 'Tarjetas', 'Cards'),
        '${_stats.totalCards}',
        Icons.style_rounded,
      ),
      (
        _studyText(context, 'Pendientes', 'Due'),
        '${_stats.dueCards}',
        Icons.schedule_rounded,
      ),
      (
        _studyText(context, 'Repasadas hoy', 'Reviewed today'),
        '${_stats.reviewedToday}',
        Icons.today_rounded,
      ),
      (
        _studyText(context, 'Precisión', 'Accuracy'),
        _stats.totalReviews == 0
            ? '—'
            : '${_stats.retentionPercent.toStringAsFixed(0)}%',
        Icons.trending_up_rounded,
      ),
    ];
    return Wrap(
      spacing: spacing,
      runSpacing: spacing,
      children: [
        for (final item in items)
          SizedBox(
            width: tileWidth,
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(item.$3, color: theme.colorScheme.primary, size: 20),
                    const SizedBox(height: 8),
                    Text(
                      item.$2,
                      style: theme.textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.$1,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildEmpty(ThemeData theme) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          children: [
            Icon(Icons.school_outlined,
                size: 56, color: theme.colorScheme.onSurfaceVariant),
            const SizedBox(height: 12),
            Text(
              _studyText(
                  context, 'Aún no tienes tarjetas', 'No flashcards yet'),
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              _studyText(
                context,
                'Crea tarjetas desde tus subrayados y notas o añade una manualmente.',
                'Create cards from your highlights and notes or add one manually.',
              ),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCardTile(ThemeData theme, StudyCard card) {
    final due = card.dueAt.isBefore(DateTime.now().toUtc());
    return Card(
      key: ValueKey('studyCard-${card.id}'),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _showCardEditor(card: card),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color:
                                  theme.colorScheme.primary.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              card.deckName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: theme.colorScheme.primary,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          due ? Icons.notifications_active : Icons.event,
                          size: 13,
                          color: due
                              ? theme.colorScheme.primary
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            _formatStudyDate(context, card.dueAt),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      card.question,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      card.answer,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: _studyText(context, 'Opciones', 'Options'),
                onSelected: (value) {
                  if (value == 'edit') unawaited(_showCardEditor(card: card));
                  if (value == 'delete') unawaited(_deleteCard(card));
                },
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: 'edit',
                    child: Text(_studyText(context, 'Editar', 'Edit')),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: Text(_studyText(context, 'Eliminar', 'Delete')),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class StudyReviewScreen extends StatefulWidget {
  final StudyRepository repository;
  final String userId;
  final List<StudyCard> initialCards;

  const StudyReviewScreen({
    super.key,
    required this.repository,
    required this.userId,
    required this.initialCards,
  });

  @override
  State<StudyReviewScreen> createState() => _StudyReviewScreenState();
}

class _StudyReviewScreenState extends State<StudyReviewScreen> {
  int _index = 0;
  bool _showAnswer = false;
  bool _saving = false;
  int _reviewedCount = 0;

  bool get _finished => _index >= widget.initialCards.length;

  Future<void> _grade(StudyGrade grade) async {
    if (_saving || _finished) return;
    setState(() => _saving = true);
    try {
      await widget.repository.reviewCard(
        cardId: widget.initialCards[_index].id,
        grade: grade,
      );
      if (!mounted) return;
      setState(() {
        _reviewedCount++;
        _index++;
        _showAnswer = false;
        _saving = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  void _skip() {
    if (_saving || _finished) return;
    setState(() {
      _index++;
      _showAnswer = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = widget.initialCards.length;
    final card = _finished ? null : widget.initialCards[_index];
    return Scaffold(
      appBar: AppBar(
        title: Text(_studyText(context, 'Repaso', 'Review')),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Text(
                _finished ? '$total / $total' : '${_index + 1} / $total',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: _finished
                ? Card(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.celebration_rounded,
                              size: 56, color: theme.colorScheme.primary),
                          const SizedBox(height: 12),
                          Text(
                            _studyText(context, '¡Sesión completada!',
                                'Session complete!'),
                            style: theme.textTheme.headlineSmall
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _studyText(
                              context,
                              'Has repasado $_reviewedCount de $total tarjetas.',
                              'You reviewed $_reviewedCount of $total cards.',
                            ),
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 20),
                          FilledButton(
                            onPressed: () => Navigator.of(context).pop(),
                            child: Text(_studyText(context, 'Volver', 'Back')),
                          ),
                        ],
                      ),
                    ),
                  )
                : Card(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            card!.deckName,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            card.question,
                            key: const Key('studyReviewQuestion'),
                            style: theme.textTheme.headlineSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          if (!_showAnswer) ...[
                            const SizedBox(height: 24),
                            FilledButton.icon(
                              key: const Key('studyShowAnswerButton'),
                              onPressed: () =>
                                  setState(() => _showAnswer = true),
                              icon: const Icon(Icons.visibility_rounded),
                              label: Text(_studyText(
                                  context, 'Mostrar respuesta', 'Show answer')),
                            ),
                          ] else ...[
                            const Divider(height: 34),
                            Text(
                              card.answer,
                              key: const Key('studyReviewAnswer'),
                              style: theme.textTheme.titleMedium
                                  ?.copyWith(height: 1.45),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              _studyText(context, '¿Qué tal lo recordaste?',
                                  'How well did you remember?'),
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 18),
                            Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              children: [
                                _gradeButton(
                                  context,
                                  grade: StudyGrade.again,
                                  label:
                                      _studyText(context, 'Otra vez', 'Again'),
                                  color: Colors.redAccent,
                                  key: const Key('studyGradeAgain'),
                                ),
                                _gradeButton(
                                  context,
                                  grade: StudyGrade.hard,
                                  label: _studyText(context, 'Difícil', 'Hard'),
                                  color: Colors.orangeAccent,
                                  key: const Key('studyGradeHard'),
                                ),
                                _gradeButton(
                                  context,
                                  grade: StudyGrade.good,
                                  label: _studyText(context, 'Bien', 'Good'),
                                  color: Colors.lightBlueAccent,
                                  key: const Key('studyGradeGood'),
                                ),
                                _gradeButton(
                                  context,
                                  grade: StudyGrade.easy,
                                  label: _studyText(context, 'Fácil', 'Easy'),
                                  color: Colors.greenAccent,
                                  key: const Key('studyGradeEasy'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton.icon(
                                key: const Key('studySkipButton'),
                                onPressed: _saving ? null : _skip,
                                icon: const Icon(Icons.skip_next_rounded),
                                label:
                                    Text(_studyText(context, 'Saltar', 'Skip')),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  Widget _gradeButton(
    BuildContext context, {
    required StudyGrade grade,
    required String label,
    required Color color,
    Key? key,
  }) {
    return OutlinedButton.icon(
      key: key,
      style: OutlinedButton.styleFrom(
        foregroundColor: color,
        side: BorderSide(color: color.withValues(alpha: 0.6)),
      ),
      onPressed: _saving ? null : () => _grade(grade),
      icon: const SizedBox.shrink(),
      label: Text(label),
    );
  }
}
