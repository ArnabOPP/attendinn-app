import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:audioplayers/audioplayers.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:http/http.dart' as http;
import 'package:mime/mime.dart';
import 'dart:io';

class ChatMessage {
  final String text;
  final bool isUser;
  ChatMessage({required this.text, required this.isUser});
}

class StudyHelperPage extends StatefulWidget {
  const StudyHelperPage({Key? key}) : super(key: key);

  @override
  _StudyHelperPageState createState() => _StudyHelperPageState();
}

class _StudyHelperPageState extends State<StudyHelperPage> {
  final List<ChatMessage> _messages = [];
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  
  stt.SpeechToText _speech = stt.SpeechToText();
  AudioPlayer _audioPlayer = AudioPlayer();
  
  bool _isVerbalMode = false;
  bool _isListening = false;
  bool _isLoading = false;
  
  File? _selectedFile;
  String? _selectedFileName;

  @override
  void initState() {
    super.initState();
    _initSpeech();
    _audioPlayer.onPlayerStateChanged.listen((state) {
      if (state == PlayerState.completed && _isVerbalMode) {
        // Automatically resume listening when AI finishes speaking
        _startListening();
      }
    });
  }

  void _initSpeech() async {
    await Permission.microphone.request();
    await _speech.initialize();
  }

  void _toggleVerbalMode() {
    setState(() {
      _isVerbalMode = !_isVerbalMode;
    });
    if (_isVerbalMode) {
      _startListening();
    } else {
      _stopListening();
      _audioPlayer.stop();
    }
  }

  void _startListening() async {
    // FIX: Ask for permission again if it was denied previously
    var status = await Permission.microphone.status;
    if (status.isDenied) {
      status = await Permission.microphone.request();
    }

    if (status.isGranted) {
      setState(() => _isListening = true);
      _speech.listen(
        onResult: (val) {
          _controller.text = val.recognizedWords;
          if (val.hasConfidenceRating && val.confidence > 0 && _speech.isNotListening) {
             _sendMessage();
          }
        },
        listenFor: const Duration(seconds: 30),
      );
    }
  }

  void _stopListening() async {
    setState(() => _isListening = false);
    await _speech.stop();
  }

  Future<void> _sendMessage() async {
    if (_controller.text.trim().isEmpty) return;

    final prompt = _controller.text;
    setState(() {
      _messages.add(ChatMessage(text: prompt, isUser: true));
      _controller.clear();
      _isLoading = true;
      _isListening = false; // Stop listening while waiting
    });
    
    _scrollToBottom();

    try {
      var request = http.MultipartRequest(
        'POST',
        Uri.parse('https://attendinn-backend.vercel.app/api/ai/chat')
      );
      
      request.fields['prompt'] = prompt;
      request.fields['requestAudio'] = _isVerbalMode.toString();

      if (_selectedFile != null) {
        request.files.add(
          await http.MultipartFile.fromPath('file', _selectedFile!.path)
        );
      }

      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final String reply = data['reply']?.toString() ?? "";
        
        setState(() {
          _messages.add(ChatMessage(
            text: reply.trim().isNotEmpty ? reply : "I didn't generate any text. Please try again.", 
            isUser: false
          ));
        });
        _scrollToBottom();
        
        if (_isVerbalMode && data['audioBase64'] != null) {
           final bytes = base64Decode(data['audioBase64']);
           await _audioPlayer.play(BytesSource(bytes));
        } else if (_isVerbalMode) {
           // Resume listening if no audio was returned
           _startListening();
        }
      } else {
        Map<String, dynamic> errorData = {};
        try {
          errorData = jsonDecode(response.body);
        } catch (_) {}
        throw Exception(errorData['error'] ?? 'Server returned status ${response.statusCode}');
      }
    } catch (e) {
      setState(() {
        _messages.add(ChatMessage(text: "Error connecting to AI. $e", isUser: false));
      });
      if (_isVerbalMode) _startListening();
    } finally {
      setState(() {
         _isLoading = false;
         _selectedFile = null;
         _selectedFileName = null;
      });
      _scrollToBottom();
    }
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _showAttachmentOptions() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20))
      ),
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.photo_library, color: Color(0xFF6B4EE6)),
                title: const Text('Attach Image'),
                onTap: () async {
                  Navigator.pop(context);
                  final ImagePicker picker = ImagePicker();
                  final XFile? image = await picker.pickImage(source: ImageSource.gallery);
                  if (image != null) {
                    setState(() {
                       _selectedFile = File(image.path);
                       _selectedFileName = image.name;
                    });
                  }
                },
              ),
              ListTile(
                leading: const Icon(Icons.picture_as_pdf, color: Colors.red),
                title: const Text('Attach File / PDF'),
                onTap: () async {
                  Navigator.pop(context);
                  FilePickerResult? result = await FilePicker.platform.pickFiles(type: FileType.any);
                  if (result != null && result.files.single.path != null) {
                     setState(() {
                        _selectedFile = File(result.files.single.path!);
                        _selectedFileName = result.files.single.name;
                     });
                  }
                },
              ),
            ],
          ),
        );
      }
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: Row(
          children: [
            Image.asset('assets/images/company_logo.png', height: 28),
            const SizedBox(width: 8),
            const Text('Study Helper AI', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ],
        ),
        backgroundColor: const Color(0xFF6B4EE6),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.all(16),
              itemCount: _messages.length,
              itemBuilder: (context, index) {
                final msg = _messages[index];
                return Align(
                  alignment: msg.isUser ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: msg.isUser ? const Color(0xFF6B4EE6) : Colors.white,
                      borderRadius: BorderRadius.circular(20).copyWith(
                        bottomRight: msg.isUser ? const Radius.circular(0) : const Radius.circular(20),
                        bottomLeft: msg.isUser ? const Radius.circular(20) : const Radius.circular(0),
                      ),
                      boxShadow: [
                        if (!msg.isUser) BoxShadow(color: Colors.grey.withOpacity(0.1), spreadRadius: 1, blurRadius: 4, offset: const Offset(0, 1))
                      ]
                    ),
                    child: Text(
                      msg.text,
                      style: TextStyle(
                        color: msg.isUser ? Colors.white : const Color(0xFF3E3636),
                        fontSize: 16,
                      ),
                    ),
                  ).animate().fadeIn(duration: 300.ms).slideY(begin: 0.1, end: 0),
                );
              },
            ),
          ),
          
          if (_isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: CircularProgressIndicator(color: Color(0xFF6B4EE6)),
            ),
            
          // File Preview Attachment Chip
          if (_selectedFile != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              color: Colors.white,
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.grey[200],
                      borderRadius: BorderRadius.circular(12)
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                           _selectedFileName!.endsWith('.pdf') ? Icons.picture_as_pdf : Icons.image, 
                           size: 16, 
                           color: _selectedFileName!.endsWith('.pdf') ? Colors.red : Colors.blue
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _selectedFileName!.length > 20 
                              ? '${_selectedFileName!.substring(0, 17)}...' 
                              : _selectedFileName!,
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)
                        ),
                        const SizedBox(width: 8),
                        GestureDetector(
                          onTap: () {
                            setState(() {
                              _selectedFile = null;
                              _selectedFileName = null;
                            });
                          },
                          child: const Icon(Icons.close, size: 16, color: Colors.grey),
                        )
                      ],
                    ),
                  )
                ],
              ),
            ),
            
          // Bottom Input Bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [BoxShadow(color: Colors.grey.withOpacity(0.1), spreadRadius: 1, blurRadius: 10, offset: const Offset(0, -1))]
            ),
            child: SafeArea(
              child: Row(
                children: [
                   IconButton(
                    icon: const Icon(Icons.attach_file, color: Colors.grey),
                    onPressed: _showAttachmentOptions,
                  ),
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.grey[100],
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: TextField(
                        controller: _controller,
                        enabled: !_isVerbalMode,
                        decoration: InputDecoration(
                          hintText: _isVerbalMode ? 'Listening...' : 'Type a message...',
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        ),
                        onSubmitted: (_) => _sendMessage(),
                      ),
                    ),
                  ),
                  
                  // Verbal Mode Toggle
                  GestureDetector(
                    onTap: _toggleVerbalMode,
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: _isVerbalMode ? Colors.red.withOpacity(0.1) : Colors.transparent,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        _isVerbalMode ? Icons.mic : Icons.mic_none,
                        color: _isVerbalMode ? Colors.red : Colors.grey,
                      ).animate(
                        target: _isListening ? 1 : 0, 
                        onPlay: (controller) => controller.repeat(reverse: true)
                      ).scaleXY(begin: 1.0, end: 1.2, duration: 600.ms),
                    ),
                  ),
                  
                  // Send Button
                  if (!_isVerbalMode) // Only show send when not in forced verbal mode
                    IconButton(
                      icon: const Icon(Icons.send, color: Color(0xFF6B4EE6)),
                      onPressed: _sendMessage,
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
