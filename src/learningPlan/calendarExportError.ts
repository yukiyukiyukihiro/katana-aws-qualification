export type CalendarExportFailure = 'selection' | 'date' | 'time' | 'overlap';

export class CalendarExportError extends Error {
  constructor(readonly cause: CalendarExportFailure) {
    super(`Invalid calendar export: ${cause}`);
  }
}
