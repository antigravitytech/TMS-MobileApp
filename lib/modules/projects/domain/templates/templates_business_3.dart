part of '../project_templates.dart';

/// Built-in templates for Business and most Specials workspaces, from the web app. Deliverable,
/// task and risk text seeds the new plan, where people can edit it.
const _businessTemplates3 = <ProjectTemplate>[
  ProjectTemplate(
    key: 'rollout',
    mode: 'Advanced',
    icon: 'MapPinned',
    roles: ['Programme lead', 'Site engineer', 'Trainer'],
    budget: 10000000,
    deliverables: [
      TemplateDeliverable(
        key: 'design',
        name: 'Solution design',
        role: 'Programme lead',
        accept: 'Design gate approved by sponsor',
        budget: 1500000,
        tasks: [
          TemplateTask('Requirements workshops', 3, 18),
          TemplateTask('Solution design document', 4, 24),
        ],
      ),
      TemplateDeliverable(
        key: 'lagos',
        name: 'Lagos site live',
        role: 'Site engineer',
        after: ['design'],
        milestone: 'Lagos live',
        accept: 'Branch manager signs go-live',
        budget: 2500000,
        tasks: [
          TemplateTask('Install POS — Lagos', 5, 40),
          TemplateTask('Train Lagos staff', 2, 12),
        ],
      ),
      TemplateDeliverable(
        key: 'abuja',
        name: 'Abuja site live',
        role: 'Site engineer',
        after: ['lagos'],
        milestone: 'Abuja live',
        accept: 'Abuja readiness gate approved',
        budget: 2500000,
        tasks: [
          TemplateTask('Install POS — Abuja', 6, 48),
          TemplateTask('Train Abuja staff', 2, 12),
        ],
      ),
      TemplateDeliverable(
        key: 'kano',
        name: 'Kano site live',
        role: 'Site engineer',
        after: ['abuja'],
        milestone: 'Kano live',
        accept: 'Kano readiness gate approved',
        budget: 2500000,
        tasks: [
          TemplateTask('Install POS — Kano', 6, 48),
          TemplateTask('Train Kano staff', 2, 12),
        ],
      ),
      TemplateDeliverable(
        key: 'training',
        name: 'Staff trained & handed over',
        role: 'Trainer',
        after: ['kano'],
        milestone: 'Programme handover',
        accept: 'Operations accepts support handover',
        budget: 1000000,
        tasks: [
          TemplateTask('Train-the-trainer', 2, 12),
          TemplateTask('Support handover', 1, 6),
        ],
      ),
    ],
    risks: [
      TemplateRisk(
        'Terminal shipment delayed at port',
        'Order spares early; track the shipment weekly',
      ),
      TemplateRisk(
        'Site power unstable in Kano',
        'Confirm generator backup before install',
      ),
    ],
    automations: [
      'AUTO-01',
      'AUTO-02',
      'AUTO-03',
      'AUTO-04',
      'AUTO-05',
      'AUTO-06',
      'AUTO-07',
      'AUTO-08',
      'AUTO-09',
      'AUTO-13',
      'AUTO-14',
      'AUTO-16',
    ],
  ),
];
