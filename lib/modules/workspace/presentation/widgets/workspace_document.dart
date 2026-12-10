import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../../core/services/media_service.dart';
import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../individual/domain/proposal_page_layout.dart';
import '../../../individual/presentation/widgets/proposal_rendering.dart';
import '../../domain/local_workspace.dart';
import '../../domain/workspace_kind.dart';
import 'workspace_invoice.dart';
import 'workspace_proposal_editor.dart';
import 'workspace_ui.dart';

part 'workspace_document_preview.dart';

const invoiceStyles = ['modern', 'bold', 'classic', 'minimal'];
const proposalTemplates = [
  'blank',
  'design',
  'website',
  'retainer',
  'consulting',
  'event',
];
const billingPeriods = ['once', 'month', 'week', 'hour'];
const documentAccents = [
  DesignColor.purple,
  DesignColor.teal,
  DesignColor.blue,
  DesignColor.rose,
];

class DocumentDesignFields extends StatelessWidget {
  const DocumentDesignFields({
    super.key,
    required this.invoice,
    required this.values,
    required this.onChanged,
  });
  final bool invoice;
  final Map<String, String> values;
  final VoidCallback onChanged;
  @override
  Widget build(BuildContext context) {
    final style = values['style'] ?? 'modern';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        if (invoice) ...[
          DesignLabel(context.tr('workspaces.fields.style')),
          DesignChoices(
            items: [
              for (final s in invoiceStyles) context.tr('workspaces.styles.$s'),
            ],
            selected: invoiceStyles.indexOf(style),
            scroll: false,
            onChanged: (i) {
              values['style'] = invoiceStyles[i];
              onChanged();
            },
          ),
          DesignLabel(context.tr('workspaces.doc.accent')),
          Wrap(
            spacing: 8,
            children: [
              for (final (i, color) in documentAccents.indexed)
                IconButton(
                  tooltip: context.tr('workspaces.doc.color_$i'),
                  style: IconButton.styleFrom(
                    backgroundColor: color,
                    foregroundColor: DesignColor.ink,
                  ),
                  onPressed: () {
                    values['accent'] = '$i';
                    onChanged();
                  },
                  icon: Icon(
                    (int.tryParse(values['accent'] ?? '') ?? 0) == i
                        ? TmsIcons.check
                        : TmsIcons.circle,
                  ),
                ),
            ],
          ),
        ] else ...[
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: values['template'] ?? 'blank',
            decoration: InputDecoration(
              labelText: context.tr('workspaces.fields.template'),
            ),
            items: [
              for (final t in proposalTemplates)
                DropdownMenuItem(
                  value: t,
                  child: Text(context.tr('workspaces.templates.$t')),
                ),
            ],
            onChanged: (t) {
              if (t == null) return;
              final previous = values['template'] ?? 'blank';
              final body = values['documentBody'] ?? '';
              if (body.isEmpty ||
                  (previous != 'blank' &&
                      body ==
                          context.tr('workspaces.template_body.$previous'))) {
                values['documentBody'] = t == 'blank'
                    ? ''
                    : context.tr('workspaces.template_body.$t');
              }
              values['template'] = t;
              onChanged();
            },
          ),
          ProposalEditor(
            key: ValueKey(values['template']),
            text: values['documentBody'] ?? '',
            onChanged: (s) => values['documentBody'] = s,
          ),
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: values['billingPeriod'] ?? 'once',
            decoration: InputDecoration(
              labelText: context.tr('workspaces.fields.billingPeriod'),
            ),
            items: [
              for (final b in billingPeriods)
                DropdownMenuItem(
                  value: b,
                  child: Text(context.tr('workspaces.period.$b')),
                ),
            ],
            onChanged: (b) {
              if (b != null) values['billingPeriod'] = b;
            },
          ),
        ],
        if (invoice)
          for (final k in [
            'invoiceFrom',
            'fromDetails',
            'clientDetails',
            'paymentDetails',
            'discount',
            'tax',
          ])
            DesignField(
              label: context.tr('workspaces.fields.$k'),
              initialValue: values[k],
              keyboardType: ['discount', 'tax'].contains(k)
                  ? const TextInputType.numberWithOptions(decimal: true)
                  : null,
              onChanged: (s) => values[k] = s.trim(),
            ),
      ],
    );
  }
}
