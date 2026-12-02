part of '../project_templates.dart';

/// Built-in templates for Individual (freelance) workspaces, from the web app. Deliverable,
/// task and risk text seeds the new plan, where people can edit it.
const _gigTemplates1 = <ProjectTemplate>[
  ProjectTemplate(
    key: 'brand',
    icon: 'Palette',
    roles: ['Owner'],
    deliverables: [
      TemplateDeliverable(
        key: 'brief',
        name: 'Brief agreed',
        role: 'Owner',
        accept: 'Client confirms the brief',
        tasks: [
          TemplateTask('Discovery call', 1, 1),
          TemplateTask('Write the brief', 1, 2),
        ],
      ),
      TemplateDeliverable(
        key: 'concepts',
        name: 'Concepts shared',
        role: 'Owner',
        after: ['brief'],
        milestone: 'Concepts',
        accept: 'Client picks a direction',
        tasks: [
          TemplateTask('Moodboard', 1, 3),
          TemplateTask('Three logo concepts', 3, 12),
        ],
      ),
      TemplateDeliverable(
        key: 'final',
        name: 'Final files delivered',
        role: 'Owner',
        after: ['concepts'],
        milestone: 'Handover',
        accept: 'Client signs off the final pack',
        tasks: [
          TemplateTask('Refine the chosen concept', 2, 8),
          TemplateTask('Brand guide', 2, 8),
          TemplateTask('Export and send files', 1, 2),
        ],
      ),
    ],
    risks: [
      TemplateRisk('Too many revision rounds', 'Agree two rounds in the brief'),
    ],
    automations: ['AUTO-01', 'AUTO-02'],
  ),
  ProjectTemplate(
    key: 'site',
    icon: 'Globe',
    roles: ['Owner'],
    deliverables: [
      TemplateDeliverable(
        key: 'plan',
        name: 'Sitemap and content',
        role: 'Owner',
        accept: 'Client approves pages and copy',
        tasks: [
          TemplateTask('Kick-off call', 1, 1),
          TemplateTask('Sitemap', 1, 2),
          TemplateTask('Collect content', 3, 3),
        ],
      ),
      TemplateDeliverable(
        key: 'design',
        name: 'Design approved',
        role: 'Owner',
        after: ['plan'],
        milestone: 'Design sign-off',
        accept: 'Client approves the design',
        tasks: [
          TemplateTask('Homepage design', 2, 8),
          TemplateTask('Inner pages', 2, 8),
        ],
      ),
      TemplateDeliverable(
        key: 'build',
        name: 'Site live',
        role: 'Owner',
        after: ['design'],
        milestone: 'Go-live',
        accept: 'Site live on the client’s domain',
        tasks: [
          TemplateTask('Build the pages', 4, 20),
          TemplateTask('Test on phones', 1, 3),
          TemplateTask('Launch', 1, 2),
        ],
      ),
    ],
    risks: [
      TemplateRisk(
        'Content arrives late',
        'Set a content deadline at kick-off',
      ),
    ],
    automations: ['AUTO-01', 'AUTO-02'],
  ),
  ProjectTemplate(
    key: 'retainer',
    icon: 'Repeat',
    roles: ['Owner'],
    deliverables: [
      TemplateDeliverable(
        key: 'month',
        name: 'This month’s work',
        role: 'Owner',
        accept: 'Client receives the monthly report',
        tasks: [
          TemplateTask('Plan the month with the client', 1, 1),
          TemplateTask('Weekly deliverables', 15, 30),
          TemplateTask('Monthly report', 1, 2),
          TemplateTask('Send the invoice', 1, 1),
        ],
      ),
    ],
    risks: [
      TemplateRisk(
        'Scope creeps past the retainer',
        'Log extra requests as change orders',
      ),
    ],
    automations: ['AUTO-01', 'AUTO-02'],
  ),
  ProjectTemplate(
    key: 'shoot',
    icon: 'Camera',
    roles: ['Owner'],
    deliverables: [
      TemplateDeliverable(
        key: 'prep',
        name: 'Shoot planned',
        role: 'Owner',
        accept: 'Shot list and location confirmed',
        tasks: [
          TemplateTask('Shot list', 1, 2),
          TemplateTask('Book location and crew', 1, 2),
        ],
      ),
      TemplateDeliverable(
        key: 'day',
        name: 'Shoot day',
        role: 'Owner',
        after: ['prep'],
        milestone: 'Shoot',
        accept: 'All shots captured',
        tasks: [TemplateTask('Shoot', 1, 8)],
      ),
      TemplateDeliverable(
        key: 'edit',
        name: 'Edits delivered',
        role: 'Owner',
        after: ['day'],
        milestone: 'Delivery',
        accept: 'Client downloads the final edits',
        tasks: [
          TemplateTask('Select and edit', 3, 12),
          TemplateTask('Send the gallery', 1, 1),
        ],
      ),
    ],
    risks: [TemplateRisk('Rain on the day', 'Keep an indoor back-up location')],
    automations: ['AUTO-01', 'AUTO-02'],
  ),
  ProjectTemplate(
    key: 'consult',
    icon: 'Lightbulb',
    roles: ['Owner'],
    deliverables: [
      TemplateDeliverable(
        key: 'discover',
        name: 'Discovery done',
        role: 'Owner',
        accept: 'Findings shared with the client',
        tasks: [
          TemplateTask('Interviews', 2, 6),
          TemplateTask('Review documents', 2, 6),
        ],
      ),
      TemplateDeliverable(
        key: 'report',
        name: 'Recommendations',
        role: 'Owner',
        after: ['discover'],
        milestone: 'Report',
        accept: 'Client accepts the recommendations',
        tasks: [
          TemplateTask('Write the report', 3, 10),
          TemplateTask('Present to the client', 1, 2),
        ],
      ),
    ],
    risks: [
      TemplateRisk('Key people unavailable', 'Book interviews in week one'),
    ],
    automations: ['AUTO-01', 'AUTO-02'],
  ),
];
