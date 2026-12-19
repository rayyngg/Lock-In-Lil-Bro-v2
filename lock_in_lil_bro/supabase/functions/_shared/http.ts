import { SoCLaaSError } from './soclaas.ts';

export function responses(methods?: string) {
  const headers = {
    'Access-Control-Allow-Origin': '*',
    'Access-Control-Allow-Headers':
      'authorization, x-client-info, apikey, content-type',
    ...(methods ? { 'Access-Control-Allow-Methods': methods } : {}),
  };

  function jsonResponse(body: unknown, status = 200) {
    return new Response(JSON.stringify(body), {
      status,
      headers: { ...headers, 'Content-Type': 'application/json' },
    });
  }

  function errorResponse(error: unknown) {
    if (error instanceof SoCLaaSError) {
      return jsonResponse({ error: error.message }, error.status);
    }
    return jsonResponse({ error: 'Unexpected Edge Function error.' }, 500);
  }

  return {
    preflight: () => new Response('ok', { headers }),
    jsonResponse,
    errorResponse,
  };
}
