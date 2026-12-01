part of '../project_templates.dart';

/// Built-in templates for Individual (freelance) workspaces, from the web app. Deliverable,
/// task and risk text seeds the new plan, where people can edit it.
const _gigTemplates2 = <ProjectTemplate>[
  ProjectTemplate(
    key: 'catering',
    icon: 'ChefHat',
    roles: ['Owner'],
    deliverables: [
      TemplateDeliverable(
        key: 'menu',
        name: 'Menu agreed',
        role: 'Owner',
        accept: 'Client confirms menu, numbers and price',
        tasks: [
          TemplateTask('Tasting or menu call', 1, 1),
          TemplateTask('Send the quote', 1, 1),
          TemplateTask('Collect the deposit', 1, 1),
        ],
      ),
      TemplateDeliverable(
        key: 'prep',
        name: 'Food prepared',
        role: 'Owner',
        after: ['menu'],
        accept: 'Everything cooked and packed',
        tasks: [TemplateTask('Market run', 1, 4), TemplateTask('Cook', 1, 10)],
      ),
      TemplateDeliverable(
        key: 'serve',
        name: 'Event served',
        role: 'Owner',
        after: ['prep'],
        milestone: 'Event day',
        accept: 'Guests served; balance paid',
        tasks: [
          TemplateTask('Deliver and set up', 1, 3),
          TemplateTask('Collect the balance', 1, 1),
        ],
      ),
    ],
    risks: [
      TemplateRisk(
        'Guest numbers change late',
        'Fix numbers three days before',
      ),
    ],
    automations: ['AUTO-01', 'AUTO-02'],
  ),
  ProjectTemplate(
    key: 'tailor',
    icon: 'Scissors',
    roles: ['Owner'],
    deliverables: [
      TemplateDeliverable(
        key: 'measure',
        name: 'Measurements and fabric',
        role: 'Owner',
        accept: 'Style, measurements and fabric confirmed',
        tasks: [
          TemplateTask('Take measurements', 1, 1),
          TemplateTask('Agree the style and price', 1, 1),
          TemplateTask('Collect fabric and deposit', 1, 1),
        ],
      ),
      TemplateDeliverable(
        key: 'sew',
        name: 'Outfit sewn',
        role: 'Owner',
        after: ['measure'],
        milestone: 'Fitting',
        accept: 'Fitting done',
        tasks: [
          TemplateTask('Cut and sew', 4, 12),
          TemplateTask('First fitting', 1, 1),
        ],
      ),
      TemplateDeliverable(
        key: 'deliver',
        name: 'Delivered',
        role: 'Owner',
        after: ['sew'],
        milestone: 'Pick-up',
        accept: 'Client collects and pays the balance',
        tasks: [
          TemplateTask('Adjustments', 1, 3),
          TemplateTask('Hand over and collect balance', 1, 1),
        ],
      ),
    ],
    risks: [TemplateRisk('Fabric short', 'Check yardage at the first meeting')],
    automations: ['AUTO-01', 'AUTO-02'],
  ),
  ProjectTemplate(
    key: 'tutor',
    icon: 'BookOpen',
    roles: ['Owner'],
    deliverables: [
      TemplateDeliverable(
        key: 'plan',
        name: 'Lesson plan',
        role: 'Owner',
        accept: 'Parent agrees goals and schedule',
        tasks: [
          TemplateTask('Assess the student', 1, 1),
          TemplateTask('Agree goals and fees', 1, 1),
        ],
      ),
      TemplateDeliverable(
        key: 'lessons',
        name: 'Lessons this month',
        role: 'Owner',
        after: ['plan'],
        accept: 'All lessons held',
        tasks: [
          TemplateTask('Weekly lessons', 20, 16),
          TemplateTask('Homework check-ins', 20, 4),
        ],
      ),
      TemplateDeliverable(
        key: 'report',
        name: 'Progress report',
        role: 'Owner',
        after: ['lessons'],
        milestone: 'Report',
        accept: 'Parent receives the report and invoice',
        tasks: [
          TemplateTask('Write the progress report', 1, 2),
          TemplateTask('Send the invoice', 1, 1),
        ],
      ),
    ],
    risks: [TemplateRisk('Missed lessons', 'Agree a make-up lesson policy')],
    automations: ['AUTO-01', 'AUTO-02'],
  ),
  ProjectTemplate(
    key: 'social',
    icon: 'Megaphone',
    roles: ['Owner'],
    deliverables: [
      TemplateDeliverable(
        key: 'plan',
        name: 'Content calendar',
        role: 'Owner',
        accept: 'Client approves the month’s calendar',
        tasks: [
          TemplateTask('Content ideas', 1, 3),
          TemplateTask('Calendar for the month', 1, 3),
        ],
      ),
      TemplateDeliverable(
        key: 'make',
        name: 'Posts made',
        role: 'Owner',
        after: ['plan'],
        accept: 'Posts approved',
        tasks: [
          TemplateTask('Shoot and design posts', 5, 15),
          TemplateTask('Write captions', 2, 4),
        ],
      ),
      TemplateDeliverable(
        key: 'publish',
        name: 'Published and reported',
        role: 'Owner',
        after: ['make'],
        milestone: 'Month-end report',
        accept: 'Report and invoice sent',
        tasks: [
          TemplateTask('Schedule posts', 1, 2),
          TemplateTask('Monthly results report', 1, 2),
        ],
      ),
    ],
    risks: [TemplateRisk('Slow approvals', 'Agree a 24-hour approval window')],
    automations: ['AUTO-01', 'AUTO-02'],
  ),
];
