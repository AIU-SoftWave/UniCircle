import { useState, type FormEvent } from 'react';
import {
  confirmCvUpload,
  getMyCvDownloadUrl,
  isEndpointUnavailable,
  requestCvUploadUrl,
  uploadToPresignedPost,
} from '../api/client';
import type { AttachmentItem } from '../api/types';
import { PageHeader, StatusAlert } from '../components/StatusAlert';
import { formatApiError, formatBytes, formatDateTime } from '../utils/format';

const MAX_CV_BYTES = 10 * 1024 * 1024; // 10 MB per SRS §4.2

/**
 * Student Synthetic CV upload/download view (SRS §4.2, §5:
 * POST /api/users/me/cv/upload-url -> direct S3 POST -> POST /api/users/me/cv/{id}/confirm,
 * GET /api/users/me/cv/download-url).
 * TODO (#50): Verify end-to-end presigned S3 POST once #50 merges.
 */
export function MyCvPage() {
  const [file, setFile] = useState<File | null>(null);
  const [registrationId, setRegistrationId] = useState('');
  const [busy, setBusy] = useState(false);
  const [downloading, setDownloading] = useState(false);
  const [confirmedCv, setConfirmedCv] = useState<AttachmentItem | null>(null);
  const [notice, setNotice] = useState<{ kind: 'success' | 'error' | 'todo'; message: string } | null>(
    null,
  );

  async function handleUpload(e: FormEvent) {
    e.preventDefault();
    setNotice(null);

    if (!file) {
      setNotice({ kind: 'error', message: 'Select a PDF file first.' });
      return;
    }
    if (file.type !== 'application/pdf') {
      setNotice({ kind: 'error', message: 'Only PDF files (application/pdf) are allowed for CVs.' });
      return;
    }
    if (file.size > MAX_CV_BYTES) {
      setNotice({ kind: 'error', message: 'CV files must be 10 MB or smaller (SRS §4.2).' });
      return;
    }

    setBusy(true);
    try {
      const presigned = await requestCvUploadUrl({
        file_name: file.name,
        content_type: file.type,
        size_bytes: file.size,
        registration_id: registrationId.trim() || undefined,
      });

      await uploadToPresignedPost(presigned.upload_url, presigned.fields, file);
      const confirmed = await confirmCvUpload(presigned.attachment_id);
      setConfirmedCv(confirmed);
      setFile(null);
      setNotice({
        kind: 'success',
        message: `Uploaded and confirmed ${confirmed.original_filename}.`,
      });
    } catch (err) {
      if (isEndpointUnavailable(err)) {
        setNotice({
          kind: 'todo',
          message:
            'TODO (#50): /api/users/me/cv/* presigned S3 upload endpoints are not merged on the backend yet.',
        });
      } else {
        setNotice({ kind: 'error', message: formatApiError(err).message });
      }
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
      if (isEndpointUnavailable(err)) {
        setNotice({
          kind: 'todo',
          message: 'TODO (#50): GET /api/users/me/cv/download-url is not merged on the backend yet.',
        });
      } else {
        setNotice({ kind: 'error', message: formatApiError(err).message });
      }
    } finally {
      setDownloading(false);
    }
  }

  return (
    <div className="stack-lg">
      <PageHeader
        title="My Synthetic CV"
        subtitle="Upload a synthetic PDF CV directly to private Amazon S3 using a short-lived presigned POST."
      />

      <StatusAlert
        kind="todo"
        title="Phase 2 backend integration (#50)"
        message="The presigned-POST + confirm workflow is wired against SRS §5 contracts and will activate once #50 merges."
      />

      {notice && <StatusAlert kind={notice.kind} message={notice.message} />}

      <section className="card stack">
        <h2>Upload Synthetic CV (PDF, max 10 MB)</h2>
        <form onSubmit={handleUpload} className="stack">
          <label className="field">
            <span>CV File (synthetic PDF only)</span>
            <input
              type="file"
              accept="application/pdf,.pdf"
              onChange={(e) => setFile(e.target.files?.[0] ?? null)}
            />
          </label>

          <label className="field">
            <span>Optional Registration ID</span>
            <input
              type="text"
              placeholder="UUID of an existing registration (optional)"
              value={registrationId}
              onChange={(e) => setRegistrationId(e.target.value)}
            />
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
            Last confirmed: <strong>{confirmedCv.original_filename}</strong> (
            {formatBytes(confirmedCv.size_bytes)})
            {confirmedCv.confirmed_at ? ` at ${formatDateTime(confirmedCv.confirmed_at)}` : ''}
          </div>
        )}
      </section>
    </div>
  );
}
