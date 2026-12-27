import { expect, test } from 'bun:test';
import { readCalendarResponse } from '../src/learningPlan/connectedCalendarResponse';

test('calendar responses preserve valid failures but reject unreadable replies', async () => {
  const failure = { status: 'connection-required' };
  expect(await readCalendarResponse(Response.json({ providers: [] }))).toEqual({ providers: [] });
  expect(await readCalendarResponse(Response.json(failure, { status: 409 }))).toEqual(failure);
  await expect(readCalendarResponse(new Response('{', { status: 503 }))).rejects.toThrow(SyntaxError);
  await expect(readCalendarResponse(Response.json(null))).rejects.toThrow('Invalid calendar response');
  await expect(readCalendarResponse(Response.json({}))).rejects.toThrow('Invalid calendar response');
});
