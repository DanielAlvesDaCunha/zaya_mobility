import 'package:flutter/material.dart';

class EmailWithSuggestions extends StatefulWidget {
  final TextEditingController emailController;
  final bool hasError;
  final String? errorMessage;
  final Function(String) onChanged;

  const EmailWithSuggestions({
    Key? key,
    required this.emailController,
    required this.hasError,
    required this.errorMessage,
    required this.onChanged,
  }) : super(key: key);

  @override
  _EmailWithSuggestionsState createState() => _EmailWithSuggestionsState();
}

class _EmailWithSuggestionsState extends State<EmailWithSuggestions> {
  bool showSuggestions = false;

  final List<String> domains = ['@gmail.com', '@hotmail.com', '@outlook.com'];

  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(() {
      if (!_focusNode.hasFocus) {
        setState(() {
          showSuggestions = false;
        });
      }
    });
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  void _selectDomain(String domain) {
    setState(() {
      widget.emailController.text += domain;
      showSuggestions = false;
      widget.emailController.selection = TextSelection.fromPosition(
        TextPosition(offset: widget.emailController.text.length),
      );
      widget.onChanged(widget.emailController.text);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Label acima do campo
        Text(
          "E-mail",
          style: TextStyle(
            color: widget.hasError ? Colors.red : Colors.black,
            fontSize: 14,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4), // Espaço entre a label e o campo
        TextField(
          controller: widget.emailController,
          focusNode: _focusNode,
          decoration: InputDecoration(
            errorText: widget.hasError ? widget.errorMessage : null,
            border: const OutlineInputBorder(),
            enabledBorder: OutlineInputBorder(
              borderSide: BorderSide(
                color: widget.hasError ? Colors.red : Colors.grey,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderSide: BorderSide(
                color: widget.hasError ? Colors.red : Colors.blue,
              ),
            ),
          ),
          onChanged: (value) {
    setState(() {
      showSuggestions = !value.contains('@');
      widget.onChanged(value);
    });
  },

        ),
        if (showSuggestions)
          Card(
            margin: const EdgeInsets.only(top: 8),
            elevation: 4,
            child: Column(
              children: domains.map((domain) {
                return ListTile(
                  title: Text(domain),
                  onTap: () => _selectDomain(domain),
                );
              }).toList(),
            ),
          ),
      ],
    );
  }
}
