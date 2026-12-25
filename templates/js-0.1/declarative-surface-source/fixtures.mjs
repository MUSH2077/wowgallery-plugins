export default function fixtures(req) {
  if (req.url.includes('/v1/discover')) {
    const isPage2 = req.url.includes('page=2');
    return {
      status: 200,
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({
        featured: [
          { id: 'f-1', title: 'Mist Harbor', authorName: 'Atelier A', coverUrl: 'https://api.example.com/c/f1.webp', badge: '4K', aspectRatio: 0.72 },
        ],
        items: isPage2
          ? [{ id: 'g-2', title: 'Night Train', authorName: 'Atelier B', coverUrl: 'https://api.example.com/c/g2.webp', aspectRatio: 0.8 }]
          : [{ id: 'g-1', title: 'Mountain Dawn', authorName: 'Atelier A', coverUrl: 'https://api.example.com/c/g1.webp', aspectRatio: 0.68 }],
        nextCursor: isPage2 ? null : '2',
      }),
    };
  }
  if (req.url.includes('/v1/creators/')) {
    return {
      status: 200,
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({
        id: 'author-1',
        name: 'Atelier A',
        bio: 'Illustrator & archival photographer',
        avatarUrl: 'https://api.example.com/a/1.webp',
        workCount: 42,
        followers: 1280,
        works: [{ id: 'g-1', title: 'Mountain Dawn', authorName: 'Atelier A', coverUrl: 'https://api.example.com/c/g1.webp' }],
      }),
    };
  }
  if (req.url.includes('/v1/search')) {
    return {
      status: 200,
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({
        items: [{ id: 'g-1', title: 'Mountain Dawn', authorName: 'Atelier A', coverUrl: 'https://api.example.com/c/g1.webp', tags: ['dawn'] }],
        nextCursor: null,
      }),
    };
  }
  return {
    status: 200,
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify({
      id: 'g-1',
      title: 'Mountain Dawn',
      description: 'Synthetic detail fixture',
      author: { id: 'author-1', name: 'Atelier A' },
      coverUrl: 'https://api.example.com/c/g1.webp',
      tags: ['dawn'],
    }),
  };
}
