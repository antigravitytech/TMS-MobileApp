part of '../project_templates.dart';

/// Built-in templates for Family workspaces, from the web app. Deliverable,
/// task and risk text seeds the new plan, where people can edit it.
const _familyTemplates1 = <ProjectTemplate>[
  ProjectTemplate(
    key: 'trip',
    icon: 'Plane',
    roles: ['Planner', 'Packer', 'Driver'],
    budget: 800000,
    deliverables: [
      TemplateDeliverable(
        key: 'plan',
        name: 'Itinerary agreed',
        role: 'Planner',
        accept: 'Everyone has seen the day-by-day plan',
        tasks: [
          TemplateTask('Pick dates and destination', 1, 1),
          TemplateTask('Write the day-by-day plan', 1, 2),
        ],
      ),
      TemplateDeliverable(
        key: 'book',
        name: 'Travel and stay booked',
        role: 'Planner',
        after: ['plan'],
        accept: 'Tickets and hotel confirmations saved',
        tasks: [
          TemplateTask('Book flights or bus', 1, 1),
          TemplateTask('Book where we stay', 1, 1),
        ],
      ),
      TemplateDeliverable(
        key: 'pack',
        name: 'Bags packed',
        role: 'Packer',
        after: ['book'],
        accept: 'Packing list ticked for every child',
        tasks: [
          TemplateTask('Make the packing list', 1, 1),
          TemplateTask('Pack the kids’ bags', 1, 2),
          TemplateTask('Snacks and medicine', 1, 1),
        ],
      ),
      TemplateDeliverable(
        key: 'go',
        name: 'Off we go',
        role: 'Driver',
        after: ['pack'],
        milestone: 'Travel day',
        accept: 'Everyone arrived safely',
        tasks: [
          TemplateTask('Fuel and check the car', 1, 1),
          TemplateTask('Travel day', 1, 6),
        ],
      ),
    ],
    risks: [
      TemplateRisk(
        'Someone falls sick before travel',
        'Pack the first-aid kit and keep the doctor’s number',
      ),
    ],
    automations: ['AUTO-01', 'AUTO-02'],
  ),
  ProjectTemplate(
    key: 'birthday',
    icon: 'Cake',
    roles: ['Host', 'Helper'],
    budget: 250000,
    deliverables: [
      TemplateDeliverable(
        key: 'guests',
        name: 'Guests invited',
        role: 'Host',
        accept: 'Invites sent on WhatsApp',
        tasks: [
          TemplateTask('Guest list', 1, 1),
          TemplateTask('Send invites', 1, 1),
        ],
      ),
      TemplateDeliverable(
        key: 'food',
        name: 'Cake and food sorted',
        role: 'Host',
        after: ['guests'],
        accept: 'Cake ordered; menu set',
        tasks: [
          TemplateTask('Order the cake', 1, 1),
          TemplateTask('Plan small chops and drinks', 1, 2),
        ],
      ),
      TemplateDeliverable(
        key: 'deco',
        name: 'House decorated',
        role: 'Helper',
        after: ['food'],
        accept: 'Balloons up, music ready',
        tasks: [
          TemplateTask('Buy balloons and decor', 1, 2),
          TemplateTask('Decorate', 1, 3),
        ],
      ),
      TemplateDeliverable(
        key: 'party',
        name: 'Party day',
        role: 'Host',
        after: ['deco'],
        milestone: 'Party',
        accept: 'Birthday celebrated 🎉',
        tasks: [TemplateTask('Party!', 1, 4)],
      ),
    ],
    risks: [
      TemplateRisk('Cake not ready on time', 'Collect it the evening before'),
    ],
    automations: ['AUTO-01', 'AUTO-02'],
  ),
  ProjectTemplate(
    key: 'term',
    icon: 'GraduationCap',
    roles: ['Parent', 'Child'],
    budget: 900000,
    deliverables: [
      TemplateDeliverable(
        key: 'fees',
        name: 'School fees paid',
        role: 'Parent',
        accept: 'Receipt saved',
        tasks: [
          TemplateTask('Check the fee list', 1, 1),
          TemplateTask('Pay the fees', 1, 1),
        ],
      ),
      TemplateDeliverable(
        key: 'kit',
        name: 'Uniform and books ready',
        role: 'Parent',
        accept: 'Everything labelled',
        tasks: [
          TemplateTask('Buy books on the list', 1, 2),
          TemplateTask('Uniform and shoes', 1, 2),
          TemplateTask('Label everything', 1, 1),
        ],
      ),
      TemplateDeliverable(
        key: 'ready',
        name: 'Ready for resumption',
        role: 'Child',
        after: ['fees', 'kit'],
        milestone: 'Resumption day',
        accept: 'Bag packed the night before',
        tasks: [
          TemplateTask('Pack the school bag', 1, 1),
          TemplateTask('Holiday homework done', 2, 3),
        ],
      ),
    ],
    risks: [
      TemplateRisk(
        'Books out of stock',
        'Order from the school bookshop early',
      ),
    ],
    automations: ['AUTO-01', 'AUTO-02'],
  ),
  ProjectTemplate(
    key: 'move',
    icon: 'Truck',
    roles: ['Parent', 'Helper'],
    budget: 600000,
    deliverables: [
      TemplateDeliverable(
        key: 'sort',
        name: 'House sorted',
        role: 'Parent',
        accept: 'Keep, give away and sell piles done',
        tasks: [
          TemplateTask('Sort room by room', 3, 6),
          TemplateTask('Give away what we don’t need', 1, 2),
        ],
      ),
      TemplateDeliverable(
        key: 'pack',
        name: 'Boxes packed',
        role: 'Helper',
        after: ['sort'],
        accept: 'Every box labelled with its room',
        tasks: [
          TemplateTask('Get boxes and tape', 1, 1),
          TemplateTask('Pack each room', 3, 8),
        ],
      ),
      TemplateDeliverable(
        key: 'van',
        name: 'Moving day',
        role: 'Parent',
        after: ['pack'],
        milestone: 'Moving day',
        accept: 'Everything is in the new house',
        tasks: [TemplateTask('Book the van', 1, 1), TemplateTask('Move', 1, 8)],
      ),
      TemplateDeliverable(
        key: 'settle',
        name: 'Settled in',
        role: 'Parent',
        after: ['van'],
        accept: 'Light, water and internet working',
        tasks: [
          TemplateTask('Set up light and water', 1, 2),
          TemplateTask('Unpack the kitchen first', 1, 3),
        ],
      ),
    ],
    risks: [
      TemplateRisk(
        'Rain on moving day',
        'Cover the van and keep electronics in plastic',
      ),
    ],
    automations: ['AUTO-01', 'AUTO-02'],
  ),
];
