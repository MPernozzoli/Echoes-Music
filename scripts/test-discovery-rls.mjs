// Run with bun scripts/test-discovery-rls.mjs. Only denied writes are attempted.
import assert from 'node:assert/strict'
import { randomUUID } from 'node:crypto'

const base = process.env.VITE_SUPABASE_URL
const key = process.env.VITE_SUPABASE_PUBLISHABLE_KEY
assert.ok(base && key, 'The public Lovable Cloud configuration is required')
const headers = { apikey: key, Authorization: `Bearer ${key}`, 'Content-Type': 'application/json' }
async function request(table, query = '', payload) {
  return fetch(`${base}/rest/v1/${table}${query}`, {
    method: payload ? 'POST' : 'GET', headers,
    body: payload ? JSON.stringify(payload) : undefined,
  })
}
for (const table of ['anonymized_training_events', 'result_interactions', 'search_feedback']) {
  const response = await request(table, '?select=id&limit=1')
  assert.ok([401, 403].includes(response.status), `${table}: anonymous reads must be denied`)
  console.log(`PASS ${table}: anonymous reads denied`)
}
const searchID = randomUUID()
const payloads = {
  anonymized_training_events: { search_id: searchID, anonymized_session_id: 'security-regression', raw_prompt: 'security-regression' },
  result_interactions: { search_id: searchID, search_result_id: randomUUID(), interaction_type: 'click' },
  search_feedback: { search_id: searchID, feedback_label: 'positive' },
  search_results: { search_id: searchID, position: 1, track_id: 'security-regression', track_title: 'security-regression', artist_name: 'security-regression', match_explanation: 'security-regression', source_provider: 'security-regression' },
}
for (const [table, payload] of Object.entries(payloads)) {
  const response = await request(table, '', payload)
  assert.ok([401, 403].includes(response.status), `${table}: anonymous inserts must be denied`)
  const error = await response.json()
  assert.equal(error.code, '42501', `${table}: access control must reject the insert before foreign-key validation`)
  console.log(`PASS ${table}: anonymous inserts denied by access control`)
}
const results = await request('search_results', '?select=id,search_id&limit=20')
assert.equal(results.status, 200, 'Public approved results must remain readable')
for (const result of await results.json()) {
  const search = await request('searches', `?select=id,display_approved&id=eq.${result.search_id}`)
  assert.equal(search.status, 200)
  const rows = await search.json()
  assert.equal(rows.length, 1)
  assert.equal(rows[0].display_approved, true, 'Every anonymous result must belong to an approved search')
}
console.log('PASS public result reads only return approved searches')
if (process.env.PRIVATE_SEARCH_RESULT_ID) {
  const privateResult = await request('search_results', `?select=id&id=eq.${process.env.PRIVATE_SEARCH_RESULT_ID}`)
  assert.equal(privateResult.status, 200)
  assert.deepEqual(await privateResult.json(), [], 'A known private result must be hidden from anonymous readers')
  console.log('PASS known private result is hidden')
}