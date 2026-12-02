part of '../project_templates.dart';

/// Built-in templates for Church workspaces, from the web app. Deliverable,
/// task and risk text seeds the new plan, where people can edit it.
const _churchTemplates2 = <ProjectTemplate>[
  ProjectTemplate(
    key: 'building',
    icon: 'Church',
    roles: ['Owner'],
    deliverables: [
      TemplateDeliverable(
        key: 'plan',
        name: 'Project approved',
        role: 'Owner',
        accept: 'Board approves drawings and budget',
        tasks: [
          TemplateTask('Drawings and bill of quantities', 10, 8),
          TemplateTask('Board approval', 2, 1),
        ],
      ),
      TemplateDeliverable(
        key: 'raise',
        name: 'Funds raised',
        role: 'Owner',
        after: ['plan'],
        milestone: 'Launch Sunday',
        accept: 'Enough pledged to start',
        tasks: [
          TemplateTask('Fundraising launch service', 1, 3),
          TemplateTask('Collect pledges from members', 20, 8),
          TemplateTask('Monthly update to the church', 1, 1),
        ],
      ),
      TemplateDeliverable(
        key: 'build',
        name: 'Building work',
        role: 'Owner',
        after: ['raise'],
        milestone: 'Dedication',
        accept: 'Building completed and dedicated',
        tasks: [
          TemplateTask('Hire the contractor', 5, 3),
          TemplateTask('Construction stages', 60, 40),
          TemplateTask('Dedication service', 1, 4),
        ],
      ),
    ],
    automations: [],
  ),
  ProjectTemplate(
    key: 'carol',
    icon: 'Star',
    roles: ['Owner'],
    deliverables: [
      TemplateDeliverable(
        key: 'prep',
        name: 'Rehearsed',
        role: 'Owner',
        accept: 'Choir and drama ready',
        tasks: [
          TemplateTask('Pick carols and the drama', 2, 1),
          TemplateTask('Rehearsals', 10, 10),
          TemplateTask('Costumes and decorations', 5, 4),
        ],
      ),
      TemplateDeliverable(
        key: 'night',
        name: 'Carol service',
        role: 'Owner',
        after: ['prep'],
        milestone: 'Carol night',
        accept: 'Service held',
        tasks: [
          TemplateTask('Invite the community', 5, 2),
          TemplateTask('Carol service', 1, 4),
          TemplateTask('Gifts for the children', 1, 2),
        ],
      ),
    ],
    automations: [],
  ),
  ProjectTemplate(
    key: 'convention',
    icon: 'CalendarDays',
    roles: ['Owner'],
    deliverables: [
      TemplateDeliverable(
        key: 'plan',
        name: 'Convention planned',
        role: 'Owner',
        accept: 'Speakers and venue confirmed',
        tasks: [
          TemplateTask('Theme and speakers', 3, 2),
          TemplateTask('Venue, sound and screens', 3, 2),
          TemplateTask('Hotel and transport for speakers', 3, 2),
        ],
      ),
      TemplateDeliverable(
        key: 'publicity',
        name: 'Publicity done',
        role: 'Owner',
        after: ['plan'],
        accept: 'Flyers and social posts out',
        tasks: [
          TemplateTask('Flyers and banners', 5, 3),
          TemplateTask('Social media and radio announcements', 7, 3),
        ],
      ),
      TemplateDeliverable(
        key: 'meet',
        name: 'Convention held',
        role: 'Owner',
        after: ['publicity'],
        milestone: 'Convention',
        accept: 'All sessions held',
        tasks: [
          TemplateTask('Convention sessions', 3, 12),
          TemplateTask('Feeding and hospitality', 3, 6),
        ],
      ),
    ],
    automations: [],
  ),
  ProjectTemplate(
    key: 'welfaredrive',
    icon: 'HeartHandshake',
    roles: ['Owner'],
    deliverables: [
      TemplateDeliverable(
        key: 'collect',
        name: 'Items collected',
        role: 'Owner',
        accept: 'Food and clothes sorted',
        tasks: [
          TemplateTask('Announce the drive', 1, 1),
          TemplateTask('Collect food, clothes and money', 7, 4),
          TemplateTask('Sort and pack', 2, 4),
        ],
      ),
      TemplateDeliverable(
        key: 'give',
        name: 'Items given out',
        role: 'Owner',
        after: ['collect'],
        milestone: 'Outreach day',
        accept: 'Packs delivered and recorded',
        tasks: [
          TemplateTask('List the families to visit', 2, 2),
          TemplateTask('Distribution day', 1, 6),
          TemplateTask('Report back to the church', 1, 1),
        ],
      ),
    ],
    automations: [],
  ),
];
