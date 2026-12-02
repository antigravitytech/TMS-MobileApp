part of '../project_templates.dart';

/// Built-in templates for Individual (freelance) workspaces, from the web app. Deliverable,
/// task and risk text seeds the new plan, where people can edit it.
const _gigTemplates3 = <ProjectTemplate>[
  ProjectTemplate(
    key: 'makeup',
    icon: 'Sparkles',
    roles: ['Owner'],
    deliverables: [
      TemplateDeliverable(
        key: 'book',
        name: 'Booking confirmed',
        role: 'Owner',
        accept: 'Date, look and deposit confirmed',
        tasks: [
          TemplateTask('Agree the look', 1, 1),
          TemplateTask('Collect the deposit', 1, 1),
        ],
      ),
      TemplateDeliverable(
        key: 'trial',
        name: 'Trial session',
        role: 'Owner',
        after: ['book'],
        accept: 'Client happy with the trial',
        tasks: [TemplateTask('Trial', 1, 2)],
      ),
      TemplateDeliverable(
        key: 'day',
        name: 'The big day',
        role: 'Owner',
        after: ['trial'],
        milestone: 'Event day',
        accept: 'Client glammed; balance paid',
        tasks: [
          TemplateTask('Pack the kit', 1, 1),
          TemplateTask('Glam on the day', 1, 4),
          TemplateTask('Collect the balance', 1, 1),
        ],
      ),
    ],
    risks: [TemplateRisk('Running late on the day', 'Arrive an hour early')],
    automations: ['AUTO-01', 'AUTO-02'],
  ),
];
