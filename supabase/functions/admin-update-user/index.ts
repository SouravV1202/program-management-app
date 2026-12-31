
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers':
    'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }

  if (req.method !== 'POST') {
    return Response.json(
      { error: 'Method not allowed' },
      { status: 405, headers: corsHeaders },
    );
  }

  try {
    const url = Deno.env.get('SUPABASE_URL');
    const anonKey = Deno.env.get('SUPABASE_ANON_KEY');
    const serviceRole = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');

    if (!url || !anonKey || !serviceRole) {
      throw new Error('Server environment is not configured.');
    }

    const authHeader = req.headers.get('Authorization');
    if (!authHeader) {
      return Response.json(
        { error: 'Unauthorized' },
        { status: 401, headers: corsHeaders },
      );
    }

    const callerClient = createClient(url, anonKey, {
      global: { headers: { Authorization: authHeader } },
    });

    const { data: { user: caller }, error: authError } =
      await callerClient.auth.getUser();

    if (authError || !caller) {
      return Response.json(
        { error: 'Unauthorized' },
        { status: 401, headers: corsHeaders },
      );
    }

    const adminClient = createClient(url, serviceRole, {
      auth: {
        autoRefreshToken: false,
        persistSession: false,
      },
    });

    const { data: callerProfile } = await adminClient
      .from('profiles')
      .select('role, is_active')
      .eq('id', caller.id)
      .single();

    if (
      callerProfile?.role !== 'admin' ||
      callerProfile?.is_active !== true
    ) {
      return Response.json(
        { error: 'Active administrator access required.' },
        { status: 403, headers: corsHeaders },
      );
    }

    const body = await req.json();
    const userId = String(body.user_id ?? '').trim();

    if (!userId || userId === caller.id) {
      return Response.json(
        { error: 'Invalid target user.' },
        { status: 400, headers: corsHeaders },
      );
    }

    const { data: target } = await adminClient
      .from('profiles')
      .select('id, role')
      .eq('id', userId)
      .single();

    if (!target || target.role === 'admin') {
      return Response.json(
        { error: 'User not found or administrator account cannot be edited here.' },
        { status: 404, headers: corsHeaders },
      );
    }

    const updates: Record<string, unknown> = {};

    if (typeof body.full_name === 'string') {
      const value = body.full_name.trim();
      if (!value) throw new Error('Full name is required.');
      updates.full_name = value;
    }

    if (body.mobile_number === null ||
        typeof body.mobile_number === 'string') {
      updates.mobile_number = body.mobile_number;
    }

    const booleanFields = [
      'is_active',
      'can_view_program',
      'can_add_program',
      'can_edit_program',
      'can_delete_program',
      'can_generate_poster',
    ];

    for (const field of booleanFields) {
      if (typeof body[field] === 'boolean') {
        updates[field] = body[field];
      }
    }

    if (Object.keys(updates).length === 0) {
      throw new Error('No valid fields supplied.');
    }

    const { data, error } = await adminClient
      .from('profiles')
      .update(updates)
      .eq('id', userId)
      .select('id, full_name, mobile_number, is_active')
      .single();

    if (error) throw error;

    return Response.json(
      { success: true, user: data },
      { status: 200, headers: corsHeaders },
    );
  } catch (error) {
    const message =
      error instanceof Error ? error.message : 'Unexpected server error';

    return Response.json(
      { error: message },
      { status: 400, headers: corsHeaders },
    );
  }
});