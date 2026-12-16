import { useEffect, useState, type FormEvent } from 'react';
import {
  confirmCvUpload,
  getMyCvDownloadUrl,
  listMyRegistrations,
  requestCvUploadUrl,
  uploadToPresignedPost,
} from '../api/client';
import type { ConfirmAttachmentResponse, StudentRegistrationItem } from '../api/types';
import { PageHeader, StatusAlert } from '../components/StatusAlert';
import { formatApiError, formatBytes, formatDateTime } from '../utils/format';

const MAX_CV_BYTES = 10 * 1024 * 1024; // 10 MB per SRS §4.2

/**
 * Student Synthetic CV upload/download view (SRS §4.2, §5, #50:
 * POST /api/users/me/cv/upload-url -> direct S3 POST -> POST /api/users/me/cv/{id}/confirm,
 * GET /api/users/me/cv/download-url).
 */
export function MyCvPage() {
  const [file, setFile] = useState<File | null>(null);
  const [inputKey, setInputKey] = useState(0);
  const [registrationId, setRegistrationId] = useState('');
  const [registrations, setRegistrations] = useState<StudentRegistrationItem[]>([]);
  const [busy, setBusy] = useState(false);
  const [downloading, setDownloading] = useState(false);
  const [confirmedCv, setConfirmedCv] = useState<{
    fileName: string;
    result: ConfirmAttachmentResponse;
  } | null>(null);
  const [notice, setNotice] = useState<{
    kind: 'success' | 'error';
    title?: string;
    message: string;
    details?: string[];
  } | null>(null);

  useEffect(() => {
    let active = true;
    listMyRegistrations(50, 0)
      .then((page) => {
        if (active) setRegistrations(page.items);
      })
      .catch(() => {
        // Non-fatal: student can still upload a CV without linking a registration.
      });
    return () => {
      active = false;
    };
  }, []);

  async function handleUpload(e: FormEvent) {
    e.preventDefault();
    setNotice(null);

    if (!file) {
      setNotice({ kind: 'error', title: 'No file selected', message: 'Select a PDF file first.' });
      return;
    }
    if (file.size <= 0) {
      setNotice({
        kind: 'error',
        title: 'Empty file',
        message: 'The selected PDF file is empty (0 bytes).',
      });
      return;
    }
    if (file.type !== 'application/pdf') {
      setNotice({
        kind: 'error',
        title: 'Unsupported file type (415)',
        message: 'Only PDF files (application/pdf) are allowed for CVs.',
      });
      return;
    }
    if (file.size > MAX_CV_BYTES) {
      setNotice({
        kind: 'error',
        title: 'File too large (413)',
        message: 'CV files must be 10 MB or smaller (SRS §4.2).',
      });
      return;
    }

    setBusy(true);
    try {
      const presigned = await requestCvUploadUrl({
        content_type: file.type,
        size_bytes: file.size,
        file_name: file.name,
        registration_id: registrationId || undefined,
      });

      await uploadToPresignedPost(presigned.upload_url, presigned.fields, file);
      const confirmed = await confirmCvUpload(presigned.attachment_id);
      setConfirmedCv({ fileName: file.name, result: confirmed });
      setFile(null);
      setInputKey((k) => k + 1);
      setNotice({
        kind: 'success',
        title: 'CV uploaded',
        message: `Uploaded and confirmed ${file.name} (${formatBytes(confirmed.size_bytes)}).`,
      });
    } catch (err) {
      const formatted = formatApiError(err);
      setNotice({
        kind: 'error',
        title: formatted.title,
        message: formatted.message,
        details: formatted.details,
      });
    } finally {
      setBusy(false);
    }
  }

  async function handleDownload() {
    setDownloading(true);
    setNotice(null);
    try {
      const res = await getMyCvDownloadUrl();
      window.open(res.download_url, '_blank', 'noopener,noreferrer');
    } catch (err) {
      const formatted = formatApiError(err);
      setNotice({
        kind: 'error',
        title: formatted.title,
        message: formatted.message,
        details: formatted.details,
      });
    } finally {
      setDownloading(false);
    }
  }

  return (
    <div className="stack-lg">
      <PageHeader
        title="My Synthetic CV"
        subtitle="Upload a synthetic PDF CV directly to private Amazon S3 using a short-lived presigned POST, and download your latest confirmed CV."
      />

      {notice && (
        <StatusAlert
          kind={notice.kind}
          title={notice.title}
          message={notice.message}
          details={notice.details}
        />
      )}

      <section className="card stack">
        <h2>Upload Synthetic CV (PDF, max 10 MB)</h2>
        <form onSubmit={handleUpload} className="stack">
          <label className="field">
            <span>CV File (synthetic PDF only)</span>
            <input
              key={inputKey}
              type="file"
              accept="application/pdf,.pdf"
              onChange={(e) => setFile(e.target.files?.[0] ?? null)}
            />
          </label>

          <label className="field">
            <span>Link to Registration (optional)</span>
            <select value={registrationId} onChange={(e) => setRegistrationId(e.target.value)}>
              <option value="">None (account-level CV)</option>
              {registrations.map((reg) => (
                <option key={reg.registration_id} value={reg.registration_id}>
                  {reg.activity.title} ({reg.status})
                </option>
              ))}
            </select>
          </label>

          <div className="button-row">
            <button type="submit" className="btn btn-primary" disabled={busy}>
              {busy ? 'Uploading to S3…' : 'Upload CV'}
            </button>
            <button
              type="button"
              className="btn btn-secondary"
              onClick={handleDownload}
              disabled={downloading}
            >
              {downloading ? 'Requesting URL…' : 'Download Latest CV'}
            </button>
          </div>
        </form>

        {confirmedCv && (
          <div className="muted small">
            Last confirmed: <strong>{confirmedCv.fileName}</strong> (
            {formatBytes(confirmedCv.result.size_bytes)}, version{' '}
            <code>{confirmedCv.result.s3_version_id.slice(0, 12)}</code>) at{' '}
            {formatDateTime(confirmedCv.result.confirmed_at)}
          </div>
        )}
      </section>
    </div>
  );
}
