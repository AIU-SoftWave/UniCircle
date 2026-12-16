import type { ReactNode } from 'react';
import type { AttachmentSummary } from '../api/types';
import { formatBytes, formatDateTime } from '../utils/format';

interface StatusAlertProps {
  readonly kind: 'error' | 'success' | 'info' | 'todo';
  readonly title?: string;
  readonly message: string;
  readonly details?: readonly string[];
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
  readonly registered: number;
  readonly capacity: number;
  readonly remainingSeats?: number;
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
  readonly title: string;
  readonly subtitle?: string;
  readonly actions?: ReactNode;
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

export function AttachmentList({
  attachments,
  downloadingId,
  onDownload,
}: {
  readonly attachments: readonly AttachmentSummary[];
  readonly downloadingId: string | null;
  readonly onDownload: (att: AttachmentSummary) => void;
}) {
  return (
    <ul className="item-list">
      {attachments.map((att) => (
        <li key={att.attachment_id} className="item-row">
          <div>
            <strong>{att.file_name || att.kind}</strong>
            <div className="muted small">
              {att.kind} · {att.content_type} · {formatBytes(att.size_bytes)} · version{' '}
              <code>{att.s3_version_id.slice(0, 12)}</code> · confirmed{' '}
              {formatDateTime(att.confirmed_at)}
            </div>
          </div>
          <button
            type="button"
            className="btn btn-secondary btn-sm"
            disabled={downloadingId === att.attachment_id}
            onClick={() => onDownload(att)}
          >
            {downloadingId === att.attachment_id ? 'Preparing link…' : 'Download'}
          </button>
        </li>
      ))}
    </ul>
  );
}

export function Pagination({
  offset,
  pageSize,
  itemCount,
  total,
  onChange,
}: {
  readonly offset: number;
  readonly pageSize: number;
  readonly itemCount: number;
  readonly total: number;
  readonly onChange: (nextOffset: number) => void;
}) {
  const hasPrev = offset > 0;
  const hasNext = offset + pageSize < total;
  return (
    <div className="pagination">
      <span className="muted small">
        Showing {offset + 1}–{Math.min(offset + itemCount, total)} of {total}
      </span>
      <div className="pagination-buttons">
        <button
          type="button"
          className="btn btn-secondary btn-sm"
          disabled={!hasPrev}
          onClick={() => onChange(Math.max(0, offset - pageSize))}
        >
          Previous
        </button>
        <button
          type="button"
          className="btn btn-secondary btn-sm"
          disabled={!hasNext}
          onClick={() => onChange(offset + pageSize)}
        >
          Next
        </button>
      </div>
    </div>
  );
}
