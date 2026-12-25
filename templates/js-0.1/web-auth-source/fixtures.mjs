export default function fixtures() {
  return {
    status: 200,
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify({
      items: [{ id: 'auth-1', title: 'Authenticated Artwork' }],
    }),
  };
}
