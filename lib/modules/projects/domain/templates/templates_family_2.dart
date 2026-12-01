part of '../project_templates.dart';

/// Built-in templates for Family workspaces, from the web app. Deliverable,
/// task and risk text seeds the new plan, where people can edit it.
const _familyTemplates2 = <ProjectTemplate>[
  ProjectTemplate(
    key: 'festive',
    icon: 'Gift',
    roles: ['Planner', 'Shopper'],
    budget: 700000,
    deliverables: [
      TemplateDeliverable(
        key: 'plan',
        name: 'Holiday plan',
        role: 'Planner',
        accept: 'We know where we’re spending Christmas',
        tasks: [
          TemplateTask('Agree the plan with family', 1, 1),
          TemplateTask('Budget for the season', 1, 1),
        ],
      ),
      TemplateDeliverable(
        key: 'gifts',
        name: 'Gifts and clothes',
        role: 'Shopper',
        after: ['plan'],
        accept: 'Everyone has their outfit',
        tasks: [
          TemplateTask('Gift list', 1, 1),
          TemplateTask('Buy clothes and gifts', 2, 4),
        ],
      ),
      TemplateDeliverable(
        key: 'home',
        name: 'Trip to the village',
        role: 'Planner',
        after: ['gifts'],
        milestone: 'Christmas',
        accept: 'Arrived and celebrated',
        tasks: [
          TemplateTask('Food shopping for the trip', 1, 3),
          TemplateTask('Travel home', 1, 6),
        ],
      ),
    ],
    risks: [
      TemplateRisk(
        'Fuel scarcity in December',
        'Buy fuel early and keep a jerrycan',
      ),
    ],
    automations: ['AUTO-01', 'AUTO-02'],
  ),
];
