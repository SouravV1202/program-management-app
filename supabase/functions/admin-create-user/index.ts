import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders });
  if (req.method !== 'POST') return Response.json({ error: 'Method not allowed' }, { status: 405, headers: corsHeaders });

  try {
    const url = Deno.env.get('SUPABASE_URL');
    const anon = Deno.env.get('SUPABASE_ANON_KEY');
    const serviceRole = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
    if (!url || !anon || !serviceRole) {
      return Response.json({ error: 'Server environment is not configured' }, { status: 500, headers: corsHeaders });
    }

    const authHeader = req.headers.get('Authorization');
    if (!authHeader) return Response.json({ error: 'Unauthorized' }, { status: 401, headers: corsHeaders });

    const callerClient = createClient(url, anon, { global: { headers: { Authorization: authHeader } } });
    const { data: { user: caller }, error: callerError } = await callerClient.auth.getUser();
    if (callerError || !caller) return Response.json({ error: 'Unauthorized' }, { status: 401, headers: corsHeaders });

    const adminClient = createClient(url, serviceRole, { auth: { autoRefreshToken: false, persistSession: false } });
    const { data: callerProfile, error: profileLookupError } = await adminClient
      .from('profiles').select('role,is_active').eq('id', caller.id).single();
    if (profileLookupError || callerProfile?.role !== 'admin' || callerProfile?.is_active !== true) {
      return Response.json({ error: 'Active administrator access required' }, { status: 403, headers: corsHeaders });
    }

    const body = await req.json();
    const email = String(body.email ?? '').trim().toLowerCase();
    const password = String(body.password ?? '');
    const fullName = String(body.full_name ?? '').trim();
    if (!/^\S+@\S+\.\S+$/.test(email) || password.length < 8 || !fullName) {
      return Response.json({ error: 'Valid email, full name and temporary password (at least 8 characters) are required' }, { status: 400, headers: corsHeaders });
    }

    const { data, error } = await adminClient.auth.admin.createUser({
      email,
      password,
      email_confirm: true,
      user_metadata: { full_name: fullName, must_change_password: true },
    });
    if (error || !data.user) {
      return Response.json({ error: error?.message ?? 'User creation failed' }, { status: 400, headers: corsHeaders });
    }

    const { error: insertError } = await adminClient.from('profiles').upsert({
      id: data.user.id,
      full_name: fullName,
      email,
      role: 'user',
      is_active: true,
      can_view_program: true,
      can_add_program: false,
      can_edit_program: false,
      can_delete_program: false,
      must_change_password: true,
    }, { onConflict: 'id' });
    if (insertError) {
      await adminClient.auth.admin.deleteUser(data.user.id);
      return Response.json({ error: insertError.message }, { status: 500, headers: corsHeaders });
    }

    return Response.json({ id: data.user.id, email, full_name: fullName, must_change_password: true }, { status: 201, headers: corsHeaders });
  } catch (error) {
    const message = error instanceof Error ? error.message : 'Unexpected server error';
    return Response.json({ error: message }, { status: 500, headers: corsHeaders });
  }
});
