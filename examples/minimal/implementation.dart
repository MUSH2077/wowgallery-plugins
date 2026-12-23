// Synthetic metadata only. No account, media, network or device access.
Future<dynamic> sourcePlugin(Map request) async {
  final operation = request['operation'];
  if (operation == 'describe') {
    return {
      'operations': ['browse', 'getWork'],
      'entries': [
        {'id': 'home', 'label': 'Collection', 'labelKey': 'home'},
      ],
    };
  }

  final work = {
    'id': 'lake',
    'title': 'Still water',
    'description': 'A study in blue.',
    'assets': [],
  };
  if (operation == 'browse') {
    return {
      'items': [work],
      'cursor': null,
    };
  }
  if (operation == 'getWork') {
    if (request['parameters']['id'] == work['id']) return work;
    return {
      '_error': 'Work not found',
      'messageKey': 'missing',
      'code': 'not_found',
    };
  }
  return {
    '_error': 'Unsupported operation',
    'messageKey': 'unsupported',
    'code': 'unsupported',
  };
}
