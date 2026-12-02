part of '../project_templates.dart';

/// Built-in templates for Business and most Specials workspaces, from the web app. Deliverable,
/// task and risk text seeds the new plan, where people can edit it.
const _businessTemplates1 = <ProjectTemplate>[
  ProjectTemplate(
    key: 'outreach',
    icon: 'PartyPopper',
    roles: ['Coordinator', 'Logistics lead', 'Volunteer lead', 'Treasurer'],
    budget: 500000,
    deliverables: [
      TemplateDeliverable(
        key: 'venue',
        name: 'Venue confirmed',
        role: 'Coordinator',
        accept: 'Coordinator confirms booking receipt',
        tasks: [
          TemplateTask('Shortlist venues', 2, 4),
          TemplateTask('Visit and book the venue', 2, 6),
        ],
      ),
      TemplateDeliverable(
        key: 'supplies',
        name: 'Supplies ready',
        role: 'Logistics lead',
        after: ['venue'],
        accept: 'Checklist ticked with photos',
        tasks: [
          TemplateTask('List supplies', 1, 2),
          TemplateTask('Buy food and water', 2, 8),
          TemplateTask('Hire sound system', 2, 4),
        ],
      ),
      TemplateDeliverable(
        key: 'vols',
        name: 'Volunteers briefed',
        role: 'Volunteer lead',
        after: ['venue'],
        accept: 'Briefing held; rota shared',
        tasks: [
          TemplateTask('Recruit volunteers', 3, 6),
          TemplateTask('Briefing meeting', 1, 3),
        ],
      ),
      TemplateDeliverable(
        key: 'event',
        name: 'Outreach delivered',
        role: 'Coordinator',
        after: ['supplies', 'vols'],
        milestone: 'Outreach day',
        accept: 'Coordinator confirms the event took place',
        tasks: [TemplateTask('Run the outreach', 1, 16)],
      ),
      TemplateDeliverable(
        key: 'recon',
        name: 'Expenditure reconciled',
        role: 'Treasurer',
        after: ['event'],
        milestone: 'Books closed',
        accept: 'Receipts match spend',
        tasks: [
          TemplateTask('Collect receipts', 1, 3),
          TemplateTask('Reconcile and report', 1, 4),
        ],
      ),
    ],
    risks: [
      TemplateRisk('Rain on the day', 'Book a covered space or canopies'),
    ],
    automations: ['AUTO-01', 'AUTO-02', 'AUTO-03', 'AUTO-04', 'AUTO-05'],
  ),
  ProjectTemplate(
    key: 'onboarding',
    icon: 'Handshake',
    roles: ['Account manager', 'Operations', 'Trainer'],
    deliverables: [
      TemplateDeliverable(
        key: 'welcome',
        name: 'Welcome sent',
        role: 'Account manager',
        accept: 'Client acknowledges welcome',
        tasks: [
          TemplateTask('Welcome call', 1, 1),
          TemplateTask('Send welcome pack', 1, 1),
        ],
      ),
      TemplateDeliverable(
        key: 'docs',
        name: 'Documents collected',
        role: 'Operations',
        after: ['welcome'],
        accept: 'All KYC documents verified',
        tasks: [
          TemplateTask('Request KYC documents', 1, 1),
          TemplateTask('Verify documents', 2, 4),
        ],
      ),
      TemplateDeliverable(
        key: 'setup',
        name: 'Setup complete',
        role: 'Operations',
        after: ['docs'],
        accept: 'Client can sign in',
        tasks: [
          TemplateTask('Create accounts', 2, 4),
          TemplateTask('Configure workspace', 2, 6),
        ],
      ),
      TemplateDeliverable(
        key: 'train',
        name: 'Training delivered',
        role: 'Trainer',
        after: ['setup'],
        milestone: 'Client live',
        accept: 'Client confirms training',
        tasks: [
          TemplateTask('Training session', 1, 3),
          TemplateTask('Follow-up Q&A', 1, 2),
        ],
      ),
    ],
    risks: [
      TemplateRisk(
        'Client documents arrive late',
        'Send reminders on day 2 and day 4',
      ),
    ],
    automations: ['AUTO-01', 'AUTO-02', 'AUTO-04'],
  ),
];
