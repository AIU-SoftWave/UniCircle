import type { ReactNode } from 'react';

interface StatusAlertProps {
  kind: 'error' | 'success' | 'info' | 'todo';
  title?: string;
  message: string;
  details?: string[];
}

export function StatusAlert({ kind, title, message, details }: StatusAlertProps) {
  return (
    <div className={`alert alert-${kind}`} role={kind === 'error' ? 'alert' : 'status'}>
      {title && <strong className="alert-title">{title}</strong>}
      <p className="alert-message">{message}</p>
      {details && details.length > 0 && (
        <ul className="alert-details">
          {details.map((item) => (
            <li key={item}>{item}</li>
          ))}
        </ul>
      )}
    </div>
  );
}

export function CapacityMeter({
  registered,
  capacity,
  remainingSeats,
}: {
  registered: number;
  capacity: number;
  remainingSeats?: number;
}) {
  const remaining = remainingSeats ?? Math.max(0, capacity - registered);
  const pct = capacity > 0 ? Math.min(100, Math.round((registered / capacity) * 100)) : 100;
  const full = remaining === 0;

  return (
    <div className="capacity-meter">
      <div className="capacity-row">
        <span>
          <strong>{registered}</strong> / {capacity} seats taken
        </span>
        <span className={`badge ${full ? 'badge-danger' : 'badge-ok'}`}>
          {full ? 'Full' : `${remaining} left`}
        </span>
      </div>
      <div className="capacity-bar" aria-hidden="true">
        <div
          className={`capacity-fill ${full ? 'capacity-fill-full' : ''}`}
          style={{ width: `${pct}%` }}
        />
      </div>
    </div>
  );
}

export function PageHeader({
  title,
  subtitle,
  actions,
}: {
  title: string;
  subtitle?: string;
  actions?: ReactNode;
}) {
  return (
    <div className="page-header">
      <div>
        <h1>{title}</h1>
        {subtitle && <p className="muted">{subtitle}</p>}
      </div>
      {actions && <div className="page-actions">{actions}</div>}
    </div>
  );
}
