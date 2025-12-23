
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:universal_html/html.dart' as html;
import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:share_plus/share_plus.dart';

class DataCollectionPage extends StatefulWidget {
  const DataCollectionPage({super.key});

  @override
  State<DataCollectionPage> createState() => _DataCollectionPageState();
}

class _DataCollectionPageState extends State<DataCollectionPage> {
  final _formKey = GlobalKey<FormState>();
  final _descriptionController = TextEditingController();
  final _recordsController = TextEditingController();
  final _domainController = TextEditingController();

  String _format = 'CSV';
  String _generatedData = '';
  bool _isLoading = false;
  bool _isConverting = false;

  final List<String> _formats = ['CSV', 'JSON'];

  Future<void> _generateDataset() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _generatedData = '';
    });

    try {
      String prompt = 'Generate a $_format dataset with ${_recordsController.text} records for: ${_descriptionController.text}';
      if (_domainController.text.isNotEmpty) {
        prompt += ' in the ${_domainController.text} domain.';
      }
      prompt += ' Ensure consistent data types, logical relationships, no missing values. Output only the dataset in proper $_format format.';

      // TODO: Replace with your actual Gemini API Key
      final model = GenerativeModel(model: 'gemini-1.5-flash', apiKey: 'AIzaSyARnj0cP9GjPSXNkUk7JBC5NWRQ2jUZQ6Y');
      final content = [Content.text(prompt)];
      
      GenerateContentResponse? response;
      int retryCount = 0;
      while (retryCount < 3) {
        try {
          response = await model.generateContent(content);
          break; 
        } catch (e) {
          if (e.toString().contains('503') || e.toString().contains('overloaded')) {
            retryCount++;
            if (retryCount == 3) rethrow; 
            await Future.delayed(const Duration(seconds: 2));
          } else {
            rethrow;
          }
        }
      }

      setState(() {
        _generatedData = response?.text ?? 'No response generated';
      });
    } catch (e) {
      setState(() {
        _generatedData = 'Error: $e';
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _convertToExcel() async {
    if (_generatedData.isEmpty) return;

    setState(() {
      _isConverting = true;
    });

    try {
      final response = await http.post(
        Uri.parse('http://127.0.0.1:5000/convert'),
        headers: {'Content-Type': 'application/json', 'Connection': 'close'},
        body: jsonEncode({
          'data': _generatedData,
          'format': _format,
        }),
      );

      if (response.statusCode == 200) {
        final bytes = response.bodyBytes;
        if (kIsWeb) {
          final blob = html.Blob([bytes]);
          final url = html.Url.createObjectUrlFromBlob(blob);
          final anchor = html.AnchorElement(href: url)
            ..setAttribute("download", "dataset.xlsx")
            ..click();
          html.Url.revokeObjectUrl(url);
        } else {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
               const SnackBar(content: Text('Conversion successful (Web download triggered)')),
            );
          }
        }
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Excel file downloaded')),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
             SnackBar(content: Text('Conversion failed. Error: ${response.body}')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
           SnackBar(content: Text('Connection failed. Is the Python server running? Error: $e')),
        );
      }
    } finally {
      setState(() {
        _isConverting = false;
      });
    }
  }

  void _copyToClipboard() {
    Clipboard.setData(ClipboardData(text: _generatedData));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Copied to clipboard')),
    );
  }

  void _shareData() {
    Share.share(_generatedData, subject: 'Generated Dataset');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(
          'Detailed Data Collection',
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold, color: Colors.white),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF2E3192), Color(0xFF1BFFFF)], 
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
      child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: Form(
                key: _formKey,
                child: ListView(
                  children: [
                    Text(
                      'Create Your Dataset',
                      style: GoogleFonts.outfit(
                        fontSize: 24,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 20),
                    _buildGlassCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextFormField(
                            controller: _descriptionController,
                            decoration: _inputDecoration('Problem Statement / Explanation', Icons.description),
                            maxLines: 3,
                            style: GoogleFonts.outfit(color: Colors.white),
                            validator: (value) => value!.isEmpty ? 'Please enter a description' : null,
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              Expanded(
                                child: DropdownButtonFormField<String>(
                                  value: _format,
                                  dropdownColor: const Color(0xFF2E3192),
                                  decoration: _inputDecoration('Format', Icons.feed),
                                  style: GoogleFonts.outfit(color: Colors.white),
                                  items: _formats.map((format) {
                                    return DropdownMenuItem(
                                      value: format,
                                      child: Text(format, style: GoogleFonts.outfit(color: Colors.white)),
                                    );
                                  }).toList(),
                                  onChanged: (value) => setState(() => _format = value!),
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: TextFormField(
                                  controller: _recordsController,
                                  decoration: _inputDecoration('Number ofRecords', Icons.numbers),
                                  style: GoogleFonts.outfit(color: Colors.white),
                                  keyboardType: TextInputType.number,
                                  validator: (value) => value!.isEmpty ? 'Required' : null,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _domainController,
                            decoration: _inputDecoration('Domain (Optional)', Icons.category),
                            style: GoogleFonts.outfit(color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton(
                      onPressed: _isLoading ? null : _generateDataset,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: const Color(0xFF2E3192),
                        padding: const EdgeInsets.symmetric(vertical: 18),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        elevation: 5,
                      ),
                      child: _isLoading
                          ? const SizedBox(height: 24, width: 24, child: CircularProgressIndicator(color: Color(0xFF2E3192)))
                          : Text(
                              'Generate Magic',
                              style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold),
                            ),
                    ),
                    const SizedBox(height: 24),
                    if (_generatedData.isNotEmpty) ...[
                      Text(
                        'Result Preview:',
                        style: GoogleFonts.outfit(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        height: 300,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.3),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.white.withOpacity(0.2)),
                        ),
                        child: SingleChildScrollView(
                          child: SelectableText(
                            _generatedData,
                            style: GoogleFonts.firaCode(color: Colors.greenAccent, fontSize: 14),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: _buildActionButton(
                              icon: Icons.copy,
                              label: 'Copy',
                              onPressed: _copyToClipboard,
                              color: Colors.cyanAccent,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: _buildActionButton(
                              icon: Icons.share,
                              label: 'Share',
                              onPressed: _shareData,
                              color: Colors.orangeAccent,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        onPressed: _isConverting ? null : _convertToExcel,
                        icon: _isConverting 
                            ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                            : const Icon(Icons.table_view, color: Colors.white),
                        label: Text(
                          _isConverting ? 'Converting...' : 'Export to Excel',
                          style: GoogleFonts.outfit(fontSize: 16, fontWeight: FontWeight.w600),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green.shade600,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                      ),
                      const SizedBox(height: 30),
                    ],
                  ],
                ),
              ),
            ),
          ),
      ),
    );
  }

  Widget _buildGlassCard({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.1),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withOpacity(0.2)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 10,
            spreadRadius: 2,
          ),
        ],
      ),
      child: child,
    );
  }

  InputDecoration _inputDecoration(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      labelStyle: GoogleFonts.outfit(color: Colors.white70),
      prefixIcon: Icon(icon, color: Colors.white70),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.white.withOpacity(0.3)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.white),
      ),
      filled: true,
      fillColor: Colors.black.withOpacity(0.1),
    );
  }

  Widget _buildActionButton({required IconData icon, required String label, required VoidCallback onPressed, required Color color}) {
    return ElevatedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, color: Colors.black87),
      label: Text(
        label,
        style: GoogleFonts.outfit(color: Colors.black87, fontWeight: FontWeight.bold),
      ),
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        padding: const EdgeInsets.symmetric(vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
