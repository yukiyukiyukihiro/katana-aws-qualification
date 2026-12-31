import { useState } from 'react';
import { usePreferences } from '../preferences';
import { firstAwsAnnouncementYear } from './awsSource';

type Props = {
  pickedOnly: boolean;
  keyword: string;
  year: string;
  onPick: (value: boolean) => void;
  onSearch: (value: string) => void;
  onYear: (value: string) => void;
};

export function AnnouncementFilters({ pickedOnly, keyword, year, onPick, onSearch, onYear }: Props) {
  const { t } = usePreferences();
  const [input, setInput] = useState(keyword);
  const currentYear = new Date().getUTCFullYear();
  return (
    <form
      className="announcements-filters"
      onSubmit={(event) => {
        event.preventDefault();
        if (input.trim() === keyword) return;
        onSearch(input.trim());
      }}
    >
      <div className="announcements-picker">
        <button
          type="button"
          className="announcement-filter-tag"
          aria-pressed={pickedOnly}
          onClick={() => {
            onPick(true);
          }}
        >
          {t('announcementsPicked')}
        </button>
        <button
          type="button"
          className="announcement-filter-tag"
          aria-pressed={!pickedOnly}
          onClick={() => {
            onPick(false);
          }}
        >
          {t('announcementsShowAll')}
        </button>
      </div>
      <label>
        {t('announcementsKeyword')}
        <input
          type="search"
          value={input}
          maxLength={100}
          onChange={(event) => setInput(event.target.value)}
        />
      </label>
      <label>
        {t('announcementsYear')}
        <select
          value={year}
          onChange={(event) => {
            onYear(event.target.value);
          }}
        >
          <option value="">{t('announcementsAllYears')}</option>
          {Array.from(
            { length: currentYear - firstAwsAnnouncementYear + 1 },
            (_, index) => currentYear - index,
          ).map((value) => (
            <option key={value} value={value}>
              {value}
            </option>
          ))}
        </select>
      </label>
      <button type="submit">{t('announcementsSearch')}</button>
    </form>
  );
}
