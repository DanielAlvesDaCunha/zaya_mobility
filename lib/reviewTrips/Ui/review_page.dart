// lib/review/review_page.dart
import 'package:flutter/material.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:syt/UniversalWidgetsS/gradient_button_review.dart';
import 'package:syt/passengerHomeScreen/Ui/PassengerHomeScreen.dart';

import 'package:syt/reviewTrips/data/service/ReviewService.dart';

class ReviewPage extends StatefulWidget {
  const ReviewPage({super.key, this.travelId});
  final int? travelId;

  @override
  State<ReviewPage> createState() => _ReviewPageState();
}

class _ReviewPageState extends State<ReviewPage> {
  double _rating = 3.5;
  final TextEditingController _commentController = TextEditingController();
  bool _isSubmitting = false;
  bool _submittedOk = false; // ✅ nova flag
  /// Texto digitado livremente (parte após as tags)
  String _manualComment = '';
  String _statusMsg = ''; // ⬅️ mensagem exibida na UI
  Color _statusColor = Colors.black; // muda p/ verde ou vermelho
  /// Tags que o usuário marcou na UI
  final Set<String> _selectedTags = {};

  /// Sugestões por nota (1‒5). Pode adaptar à vontade.
  final Map<int, List<String>> _suggestionsByStar = {
    1: [
      'Dirigiu muito rápido',
      'Não usou a rota recomendada',
      'Veículo sujo',
      'Foi indelicado',
    ],
    2: [
      'Dirigiu rápido',
      'Pouco cordial',
      'Ar-condicionado desligado',
    ],
    3: [
      'Pontual',
      'Condução ok',
      'Poderia melhorar limpeza',
    ],
    4: [
      'Condução segura',
      'Carro limpo',
      'Cordial',
    ],
    5: [
      'Excelente serviço',
      'Muito cordial',
      'Recomendo',
    ],
  };

  int get _currentStar => _rating.clamp(1, 5).round();

  /// Atualiza o campo de comentário concatenando tags + comentário manual
  void _syncCommentField() {
    final String text = [
      if (_selectedTags.isNotEmpty) _selectedTags.join(', '),
      _manualComment.trim(),
    ].where((s) => s.isNotEmpty).join(' | ');

    _commentController.value = TextEditingValue(
      text: text,
      selection: TextSelection.fromPosition(
        TextPosition(offset: text.length),
      ),
    );
  }

  Future<void> _submit() async {
    setState(() {
      _isSubmitting = true;
      _statusMsg = 'Enviando avaliação…';
      _statusColor = Colors.black;
    });

    final success = await ReviewService.submitReview(
      rating: _rating,
      comment: _buildFullComment(),
      travelId: widget.travelId,
    );

    if (!mounted) return;

    if (success) {
      setState(() {
        _isSubmitting = false;
        _submittedOk = true;
        _statusMsg = 'Corrida avaliada com sucesso!';
        _statusColor = Colors.green;
      });

      Future.delayed(const Duration(seconds: 2), () {
        if (!mounted) return;
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const PassengerHomeScreen()),
        );
      });
    } else {
      setState(() {
        _isSubmitting = false;
        _statusMsg = 'Não foi possível enviar a avaliação.';
        _statusColor = Colors.red;
      });
    }
  }

  String _buildFullComment() {
    _manualComment = _extractManualPart(_commentController.text);
    return [
      if (_selectedTags.isNotEmpty) _selectedTags.join(', '),
      _manualComment.trim(),
    ].where((s) => s.isNotEmpty).join(' | ');
  }

  /// Extrai a parte digitada manualmente (após o separador " | ")
  String _extractManualPart(String text) {
    if (_selectedTags.isEmpty) return text;
    final parts = text.split(' | ');
    if (parts.length <= 1) return '';
    return parts.sublist(1).join(' | ');
  }

  void _skipReview() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const PassengerHomeScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final starSuggestions = _suggestionsByStar[_currentStar]!;

    return Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: _isSubmitting ? null : _skipReview,
                child: const Padding(
                  padding:
                      EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Avaliar mais tarde',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Colors.blueGrey, // cor sutil
                        ),
                      ),
                      SizedBox(width: 6),
                      Icon(Icons.arrow_forward_ios_rounded,
                          size: 18, color: Colors.blueGrey),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Escolha o que se aplica:',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: starSuggestions.map((tag) {
                final bool selected = _selectedTags.contains(tag);
                return ChoiceChip(
                  label: Text(tag),
                  selected: selected,
                  onSelected: (bool v) {
                    setState(() {
                      if (v) {
                        _selectedTags.add(tag);
                      } else {
                        _selectedTags.remove(tag);
                      }
                      _syncCommentField();
                    });
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 24),
            TextField(
              controller: _commentController,
              maxLines: 4,
              onChanged: (value) {
                _manualComment = _extractManualPart(value);
              },
              decoration: const InputDecoration(
                labelText: 'Comentário adicional (opcional)',
                border: OutlineInputBorder(),
              ),
            ),
            const Spacer(),
            GradientButtonReview(
              disabled: _isSubmitting || _submittedOk,
              onPressed: _submit,
              child: _submittedOk
                  ? const Text(
                      'Corrida avaliada',
                      style: TextStyle(
                          color: Colors.white, fontWeight: FontWeight.bold),
                    )
                  : _isSubmitting
                      ? const SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color:
                                Colors.white, // spinner branco sobre gradiente
                          ),
                        )
                      : const Text(
                          'Enviar avaliação',
                          style: TextStyle(
                              color: Colors.white, fontWeight: FontWeight.bold),
                        ),
            ),
            if (_statusMsg.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  _statusMsg,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _statusColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
