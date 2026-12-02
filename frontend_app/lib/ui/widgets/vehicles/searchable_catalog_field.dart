import 'package:flutter/material.dart';
import 'package:waygo/l10n/localizations.dart';

/// Permite buscar escribiendo, pero solo guardar opciones del catálogo.
class SearchableCatalogField extends StatelessWidget {
  const SearchableCatalogField({
    super.key,
    required this.label,
    required this.options,
    required this.value,
    required this.onSelected,
    required this.validationMessage,
    this.enabled = true,
  });
  final String label;
  final List<String> options;
  final String? value;
  final ValueChanged<String> onSelected;
  final String validationMessage;
  final bool enabled;

  @override
  Widget build(BuildContext context) => FormField<String>(
    key: ValueKey('$label:$value'),
    initialValue: value,
    validator: (value) => value == null ? validationMessage : null,
    builder: (field) => InkWell(
      key: ValueKey('catalog-$label'),
      onTap: !enabled
          ? null
          : () async {
              final selected = await showDialog<String>(
                context: context,
                builder: (_) =>
                    _CatalogSearchDialog(label: label, options: options),
              );
              if (selected != null && field.mounted) {
                field.didChange(selected);
                onSelected(selected);
              }
            },
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          enabled: enabled,
          errorText: field.errorText,
          suffixIcon: const Icon(Icons.search),
        ),
        isEmpty: value == null,
        child: Text(value ?? '', maxLines: 2, overflow: TextOverflow.ellipsis),
      ),
    ),
  );
}

class _CatalogSearchDialog extends StatefulWidget {
  const _CatalogSearchDialog({required this.label, required this.options});
  final String label;
  final List<String> options;
  @override
  State<_CatalogSearchDialog> createState() => _CatalogSearchDialogState();
}

class _CatalogSearchDialogState extends State<_CatalogSearchDialog> {
  String _query = '';
  @override
  Widget build(BuildContext context) {
    final matches = widget.options
        .where(
          (option) =>
              option.toLowerCase().contains(_query.trim().toLowerCase()),
        )
        .toList();
    return AlertDialog(
      title: Text(context.l10n.selectCatalogItem(widget.label.toLowerCase())),
      content: SizedBox(
        width: double.maxFinite,
        height: 360,
        child: Column(
          children: [
            TextField(
              key: const ValueKey('catalog-search'),
              autofocus: true,
              decoration: InputDecoration(
                labelText: context.l10n.searchCatalogItem(
                  widget.label.toLowerCase(),
                ),
                prefixIcon: const Icon(Icons.search),
              ),
              onChanged: (text) => setState(() => _query = text),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: matches.isEmpty
                  ? Center(child: Text(context.l10n.noCatalogResults))
                  : ListView.builder(
                      itemCount: matches.length,
                      itemBuilder: (_, index) => ListTile(
                        title: Text(matches[index]),
                        onTap: () => Navigator.pop(context, matches[index]),
                      ),
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.l10n.cancel),
        ),
      ],
    );
  }
}
