// models/app_notification.dart (ou o nome do seu arquivo)
import 'package:hive_ce/hive.dart'; // Use hive_ce se estiver usando o fork da comunidade

// 👇👇👇 ESTA LINHA É FUNDAMENTAL E PARECE ESTAR FALTANDO NO SEU ÚLTIMO TRECHO 👇👇👇
part 'notifications_persistent.g.dart';
    
@HiveType(typeId: 0) // typeId deve ser único por classe
class AppNotification extends HiveObject {
  @HiveField(0)
  final String id;

  @HiveField(1)
  final String title;

  @HiveField(2)
  final String body;

  @HiveField(3)
  final DateTime timestamp;

  @HiveField(4)
  final String type;

  @HiveField(5)
  Map<String, dynamic>? payload;

  @HiveField(6)
  bool isRead;

  AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.timestamp,
    required this.type,
    this.payload,
    this.isRead = false,
  });
}