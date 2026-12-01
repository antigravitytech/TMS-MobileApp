part of '../project_templates.dart';

/// Built-in templates for Church workspaces, from the web app. Deliverable,
/// task and risk text seeds the new plan, where people can edit it.
const _churchTemplates1 = <ProjectTemplate>[
  ProjectTemplate(
    key: 'harvest',
    icon: 'Wheat',
    roles: ['Owner'],
    deliverables: [
      TemplateDeliverable(
        key: 'plan',
        name: 'Plan agreed',
        role: 'Owner',
        accept: 'Pastor approves the plan',
        tasks: [
          TemplateTask('Agree date, theme and guest minister', 1, 1),
          TemplateTask('Set unit targets and the bazaar list', 2, 2),
        ],
      ),
      TemplateDeliverable(
        key: 'ready',
        name: 'Church ready',
        role: 'Owner',
        after: ['plan'],
        accept: 'Hall, programme and units ready',
        tasks: [
          TemplateTask('Print and share invitations', 3, 2),
          TemplateTask('Book canopies, chairs and sound', 2, 2),
          TemplateTask('Units bring in produce', 3, 2),
        ],
      ),
      TemplateDeliverable(
        key: 'day',
        name: 'Thanksgiving day',
        role: 'Owner',
        after: ['ready'],
        milestone: 'Harvest service',
        accept: 'Service and bazaar held',
        tasks: [
          TemplateTask('Thanksgiving service', 1, 4),
          TemplateTask('Bazaar and auction', 1, 4),
        ],
      ),
      TemplateDeliverable(
        key: 'count',
        name: 'Money counted and shared',
        role: 'Owner',
        after: ['day'],
        milestone: 'Account given',
        accept: 'Finance reports the totals',
        tasks: [
          TemplateTask('Count and bank the proceeds', 1, 2),
          TemplateTask('Announce the total and thank the church', 1, 1),
        ],
      ),
    ],
    automations: [],
  ),
  ProjectTemplate(
    key: 'crusade',
    icon: 'Megaphone',
    roles: ['Owner'],
    deliverables: [
      TemplateDeliverable(
        key: 'prep',
        name: 'Ground prepared',
        role: 'Owner',
        accept: 'Venue and permits secured',
        tasks: [
          TemplateTask('Pick the community and the venue', 2, 2),
          TemplateTask('Get permits from the local authority', 3, 2),
          TemplateTask('Prayer and fasting week', 5, 2),
        ],
      ),
      TemplateDeliverable(
        key: 'team',
        name: 'Team ready',
        role: 'Owner',
        after: ['prep'],
        accept: 'Every unit knows its role',
        tasks: [
          TemplateTask('Counsellors trained', 2, 4),
          TemplateTask('Flyers, banners and street announcement', 3, 3),
          TemplateTask('Sound, lights and generator booked', 2, 2),
        ],
      ),
      TemplateDeliverable(
        key: 'night',
        name: 'Crusade held',
        role: 'Owner',
        after: ['team'],
        milestone: 'Crusade',
        accept: 'Meetings held; converts recorded',
        tasks: [
          TemplateTask('Crusade nights', 3, 12),
          TemplateTask('Record new converts and their phone numbers', 1, 3),
        ],
      ),
      TemplateDeliverable(
        key: 'follow',
        name: 'Converts followed up',
        role: 'Owner',
        after: ['night'],
        milestone: 'Follow-up done',
        accept: 'Every convert called within a week',
        tasks: [
          TemplateTask('Call every new convert', 5, 6),
          TemplateTask('Invite them to Sunday service', 1, 1),
        ],
      ),
    ],
    automations: [],
  ),
  ProjectTemplate(
    key: 'youthcamp',
    icon: 'Tent',
    roles: ['Owner'],
    deliverables: [
      TemplateDeliverable(
        key: 'plan',
        name: 'Camp planned',
        role: 'Owner',
        accept: 'Venue, speakers and budget agreed',
        tasks: [
          TemplateTask('Book the camp ground', 2, 2),
          TemplateTask('Invite speakers', 2, 1),
          TemplateTask('Set the fee and the budget', 1, 1),
        ],
      ),
      TemplateDeliverable(
        key: 'reg',
        name: 'Campers registered',
        role: 'Owner',
        after: ['plan'],
        accept: 'Fees paid; consent forms in',
        tasks: [
          TemplateTask('Open registration', 7, 2),
          TemplateTask('Collect fees and parents’ consent', 7, 3),
          TemplateTask('Arrange transport and feeding', 3, 2),
        ],
      ),
      TemplateDeliverable(
        key: 'camp',
        name: 'Camp held',
        role: 'Owner',
        after: ['reg'],
        milestone: 'Camp',
        accept: 'Everyone back home safely',
        tasks: [
          TemplateTask('Camp days', 3, 12),
          TemplateTask('Head count every morning and night', 3, 2),
        ],
      ),
    ],
    automations: [],
  ),
  ProjectTemplate(
    key: 'anniversary',
    icon: 'Cake',
    roles: ['Owner'],
    deliverables: [
      TemplateDeliverable(
        key: 'plan',
        name: 'Week of events planned',
        role: 'Owner',
        accept: 'Programme approved by the pastor',
        tasks: [
          TemplateTask('Theme and programme for the week', 2, 2),
          TemplateTask('Invite guest ministers', 2, 1),
          TemplateTask('Souvenirs and anniversary brochure', 5, 4),
        ],
      ),
      TemplateDeliverable(
        key: 'week',
        name: 'Anniversary week',
        role: 'Owner',
        after: ['plan'],
        milestone: 'Anniversary Sunday',
        accept: 'All services held',
        tasks: [
          TemplateTask('Revival nights', 3, 6),
          TemplateTask('Anniversary thanksgiving service', 1, 4),
          TemplateTask('Reception for guests', 1, 3),
        ],
      ),
      TemplateDeliverable(
        key: 'close',
        name: 'Closed out',
        role: 'Owner',
        after: ['week'],
        accept: 'Accounts and photos shared',
        tasks: [
          TemplateTask('Account for money raised', 1, 2),
          TemplateTask('Share photos and thank-you notes', 1, 1),
        ],
      ),
    ],
    automations: [],
  ),
];
