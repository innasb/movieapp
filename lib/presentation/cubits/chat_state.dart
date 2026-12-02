import 'package:equatable/equatable.dart';
import '../../domain/entities/chat_message.dart';

abstract class ChatState extends Equatable {
  const ChatState();

  @override
  List<Object?> get props => [];
}

class ChatInitial extends ChatState {}

class ChatLoading extends ChatState {}

class ChatLoaded extends ChatState {
  final List<ChatMessage> messages;
  final List<String> typingUsers;

  const ChatLoaded(
    this.messages, {
    this.typingUsers = const [],
  });

  ChatLoaded copyWith({
    List<ChatMessage>? messages,
    List<String>? typingUsers,
  }) {
    return ChatLoaded(
      messages ?? this.messages,
      typingUsers: typingUsers ?? this.typingUsers,
    );
  }

  @override
  List<Object?> get props => [messages, typingUsers];
}

class ChatError extends ChatState {
  final String message;
  const ChatError(this.message);

  @override
  List<Object?> get props => [message];
}
