export default function fixtures(req) {
  if (req.url.includes('/v1/works?')) {
    return {
      status: 200,
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({
        items: [
          {
            id: 'work-101',
            title: 'Harbor Dawn',
            author: 'Studio Sample',
            coverUrl: 'https://api.example.com/img/101.webp',
            tags: ['landscape', 'dawn'],
          },
        ],
        nextPage: null,
      }),
    };
  }
  if (req.url.endsWith('/pages')) {
    return {
      status: 200,
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({
        pages: [{ url: 'https://api.example.com/img/101-full.webp', width: 1600, height: 2400 }],
      }),
    };
  }
  return {
    status: 200,
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify({
      id: 'work-101',
      title: 'Harbor Dawn',
      description: 'Synthetic demo fixture.',
      author: { id: 'author-1', name: 'Studio Sample' },
      coverUrl: 'https://api.example.com/img/101.webp',
      tags: ['landscape'],
    }),
  };
}
