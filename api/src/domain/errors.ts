export class AppError extends Error {
  public readonly statusCode: number;
  public readonly code: string;

  constructor(statusCode: number, code: string, message: string) {
    super(message);
    this.name = new.target.name;
    this.statusCode = statusCode;
    this.code = code;
  }
}

export class ValidationError extends AppError {
  constructor(message: string) {
    super(400, 'VALIDATION_ERROR', message);
  }
}

export class UnauthorizedError extends AppError {
  constructor(message = 'Authentication is required.') {
    super(401, 'UNAUTHORIZED', message);
  }
}

export class NotFoundError extends AppError {
  constructor(message: string) {
    super(404, 'NOT_FOUND', message);
  }
}

export class IncompleteSeriesError extends AppError {
  constructor(message: string) {
    super(409, 'INCOMPLETE_SERIES', message);
  }
}

export class RateLimitError extends AppError {
  public readonly resetAtUtc: string;

  constructor(message: string, resetAtUtc: string) {
    super(429, 'RATE_LIMIT_EXCEEDED', message);
    this.resetAtUtc = resetAtUtc;
  }
}
