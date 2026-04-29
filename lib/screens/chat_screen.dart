import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import '../models/message.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../widgets/chat_bubble.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final List<Message> _messages = [];
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  
  bool _isTyping = false;
  File? _uploadedFile;
  final String _baseUrl = 'http://10.0.2.2:8000'; // 10.0.2.2 for Android Emulator, use localhost or IP for others


  @override
  void initState() {
    super.initState();
    _messages.add(
      Message(
        text: "Hello! I am your RAG Document Assistant. Please upload a document so I can read and summarize it for you.",
        isUser: false,
        timestamp: DateTime.now(),
      )
    );
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _pickFile() async {
    FilePickerResult? result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'txt', 'doc', 'docx'],
    );

    if (result != null && result.files.single.path != null) {
      setState(() {
        _uploadedFile = File(result.files.single.path!);
        _isTyping = true;
      });
      
      _messages.add(
        Message(
          text: "Uploaded document: ${result.files.single.name}",
          isUser: true,
          timestamp: DateTime.now(),
        )
      );
      _scrollToBottom();

      try {
        var request = http.MultipartRequest('POST', Uri.parse('$_baseUrl/upload'));
        request.files.add(await http.MultipartFile.fromPath('file', _uploadedFile!.path));
        
        var response = await request.send();
        var responseData = await response.stream.bytesToString();
        var jsonResponse = json.decode(responseData);

        setState(() {
          _isTyping = false;
          if (response.statusCode == 200) {
            _messages.add(
              Message(
                text: "I have successfully read the document.\n\nHere is a brief summary:\n\n${jsonResponse['summary']}\n\nFeel free to ask me any specific questions based on this document!",
                isUser: false,
                timestamp: DateTime.now(),
              )
            );
          } else {
            _messages.add(Message(text: "Error: ${jsonResponse['detail']}", isUser: false, timestamp: DateTime.now()));
          }
        });
      } catch (e) {
        setState(() {
          _isTyping = false;
          _messages.add(Message(text: "Failed to connect to backend: $e", isUser: false, timestamp: DateTime.now()));
        });
      }
      _scrollToBottom();
    }
  }

  Future<void> _handleSubmitted(String text) async {
    if (text.trim().isEmpty) return;
    
    _textController.clear();
    setState(() {
      _messages.add(
        Message(text: text, isUser: true, timestamp: DateTime.now())
      );
      _isTyping = true;
    });
    _scrollToBottom();

    if (_uploadedFile == null) {
      setState(() {
        _isTyping = false;
        _messages.add(
          Message(text: "Please upload a document first so I can answer your questions based on its context.", isUser: false, timestamp: DateTime.now())
        );
      });
      _scrollToBottom();
      return;
    }

    try {
      var response = await http.post(
        Uri.parse('$_baseUrl/query'),
        headers: {"Content-Type": "application/json"},
        body: json.encode({"question": text}),
      );

      var jsonResponse = json.decode(response.body);
      
      setState(() {
        _isTyping = false;
        if (response.statusCode == 200) {
          _messages.add(Message(text: jsonResponse['answer'], isUser: false, timestamp: DateTime.now()));
        } else {
          _messages.add(Message(text: "Error: ${jsonResponse['detail']}", isUser: false, timestamp: DateTime.now()));
        }
      });
    } catch (e) {
      setState(() {
        _isTyping = false;
        _messages.add(Message(text: "Failed to connect to backend: $e", isUser: false, timestamp: DateTime.now()));
      });
    }
    _scrollToBottom();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF15151F),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E1E2C),
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "DocuMind AI",
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
            ),
            Text(
              "RAG Assistant",
              style: TextStyle(
                fontSize: 12,
                color: Colors.white.withValues(alpha: 0.6),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.upload_file, color: Color(0xFF6C63FF)),
            onPressed: _pickFile,
            tooltip: 'Upload Document',
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              itemCount: _messages.length,
              itemBuilder: (context, index) {
                return ChatBubble(message: _messages[index]);
              },
            ),
          ),
          if (_isTyping)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 8.0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: SpinKitThreeBounce(
                  color: Theme.of(context).colorScheme.primary,
                  size: 20.0,
                ),
              ),
            ),
          _buildTextComposer(),
        ],
      ),
    );
  }

  Widget _buildTextComposer() {
    return Container(
      padding: const EdgeInsets.all(16.0),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E2C),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            offset: const Offset(0, -2),
            blurRadius: 10,
          ),
        ],
      ),
      child: SafeArea(
        child: Row(
          children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFF2A2A3C),
                  borderRadius: BorderRadius.circular(30),
                ),
                child: TextField(
                  controller: _textController,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: _uploadedFile == null 
                        ? 'Upload a document first...' 
                        : 'Ask something about the document...',
                    hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.5)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                    border: InputBorder.none,
                  ),
                  onSubmitted: _handleSubmitted,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Container(
              decoration: BoxDecoration(
                color: const Color(0xFF6C63FF),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF6C63FF).withValues(alpha: 0.4),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: IconButton(
                icon: const Icon(Icons.send, color: Colors.white),
                onPressed: () => _handleSubmitted(_textController.text),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
