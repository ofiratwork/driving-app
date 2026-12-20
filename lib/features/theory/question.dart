class Question {
  const Question({
    required this.id,
    required this.text,
    required this.options,
    required this.correct,
    required this.explanation,
    required this.topic,
    this.image,
  });

  final String id;
  final String text;
  final List<String> options;
  final int correct;
  final String explanation;
  final String topic;

  /// URL of the question's picture (sign or road situation), when it has one.
  final String? image;

  factory Question.fromJson(Map<String, dynamic> j) {
    final q = Question(
      id: j['id'] as String,
      text: j['text'] as String,
      options: (j['options'] as List).cast<String>(),
      correct: j['correct'] as int,
      explanation: j['explanation'] as String? ?? '',
      topic: j['topic'] as String? ?? 'כללי',
      image: j['image'] as String?,
    );
    if (q.correct < 0 || q.correct >= q.options.length) {
      throw FormatException('Question ${q.id}: correct index ${q.correct} out of range');
    }
    return q;
  }
}

class QuestionBank {
  const QuestionBank({required this.source, required this.questions});

  /// "sample" until the official Ministry of Transport bank is imported.
  final String source;
  final List<Question> questions;

  bool get isSample => source == 'sample';

  Question? byId(String id) {
    for (final q in questions) {
      if (q.id == id) return q;
    }
    return null;
  }

  factory QuestionBank.fromJson(Map<String, dynamic> j) {
    final qs = [for (final q in j['questions'] as List) Question.fromJson(q as Map<String, dynamic>)];
    final ids = <String>{};
    for (final q in qs) {
      if (!ids.add(q.id)) throw FormatException('Duplicate question id ${q.id}');
    }
    return QuestionBank(source: j['source'] as String? ?? 'unknown', questions: qs);
  }
}
